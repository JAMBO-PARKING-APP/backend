import base64
import hashlib
import hmac
import io
import logging
import secrets
import time
from datetime import timedelta
from urllib.parse import quote

import qrcode
import requests
from cryptography.fernet import Fernet, InvalidToken
from django.db.models import Q
from django import forms
from django.conf import settings
from django.contrib import messages
from django.contrib.auth import authenticate, login
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.tokens import default_token_generator
from django.core.cache import cache
from django.core.exceptions import ImproperlyConfigured, ValidationError
from django.http import HttpResponseRedirect
from django.shortcuts import redirect, render
from django.template.loader import render_to_string
from django.urls import reverse
from django.utils import timezone
from django.utils.decorators import method_decorator
from django.utils.encoding import force_bytes, force_str
from django.utils.html import strip_tags
from django.utils.http import url_has_allowed_host_and_scheme, urlsafe_base64_decode, urlsafe_base64_encode
from django.views import View
from django.views.decorators.cache import never_cache
from django.views.generic import TemplateView

from apps.accounts.models import User
from apps.common.constants import UserRole

logger = logging.getLogger(__name__)

MFA_PENDING_USER = 'admin_mfa_pending_user'
MFA_DEADLINE = 'admin_mfa_deadline'
MFA_PENDING_EMAIL = 'admin_mfa_pending_email'
MFA_METHOD = 'admin_mfa_method'
TOTP_SETUP_SECRET = 'admin_totp_setup_secret'
OTP_TTL_SECONDS = 600
OTP_RESEND_SECONDS = 60
MFA_SESSION_SECONDS = 1200
OTP_MAX_ATTEMPTS = 5


class EmailDeliveryError(Exception):
    pass


class OTPResendTooSoon(Exception):
    def __init__(self, retry_after):
        self.retry_after = retry_after


def _is_portal_user(user):
    return bool(user and user.is_active and (
        user.is_superuser or user.role in (UserRole.ADMIN, UserRole.OFFICER)
    ))


def _user_for_pending_request(request):
    user_id = request.session.get(MFA_PENDING_USER)
    try:
        user = User.objects.filter(pk=user_id).first()
    except (TypeError, ValueError, ValidationError):
        user = None
    if not _is_portal_user(user):
        _clear_pending_auth(request)
        return None
    deadline = request.session.get(MFA_DEADLINE, 0)
    if not isinstance(deadline, (int, float)) or deadline <= time.time():
        _clear_pending_auth(request)
        return None
    return user


def _clear_pending_auth(request):
    for key in (
        MFA_PENDING_USER,
        MFA_DEADLINE,
        MFA_PENDING_EMAIL,
        MFA_METHOD,
        TOTP_SETUP_SECRET,
        'admin_mfa_otp_expires',
    ):
        request.session.pop(key, None)


def _begin_pending_auth(request, user):
    _clear_pending_auth(request)
    request.session[MFA_PENDING_USER] = str(user.pk)
    request.session[MFA_METHOD] = 'totp' if user.admin_totp_secret else 'email'
    request.session[MFA_DEADLINE] = time.time() + MFA_SESSION_SECONDS
    request.session.set_expiry(MFA_SESSION_SECONDS)


def _safe_next_url(request, fallback='dashboard'):
    target = (
        request.session.pop('admin_mfa_next', '')
        or request.POST.get('next')
        or request.GET.get('next')
    )
    if target and url_has_allowed_host_and_scheme(
        target,
        allowed_hosts={request.get_host()},
        require_https=request.is_secure(),
    ):
        return target
    return reverse(fallback)


def _otp_cache_key(user):
    return f'admin-email-otp:{user.pk}'


def _otp_lock_key(user):
    return f'admin-mfa-lock:{user.pk}'


def _otp_digest(user, code):
    material = f'{settings.SECRET_KEY}:{user.pk}:{code}'.encode()
    return hashlib.sha256(material).hexdigest()


def _totp_fernet(secret_key):
    if not secret_key:
        raise ImproperlyConfigured('Admin TOTP encryption key is not configured.')
    key_material = hashlib.sha256(f'space-park-admin-totp:{secret_key}'.encode()).digest()
    return Fernet(base64.urlsafe_b64encode(key_material))


def _encrypt_totp_secret(secret):
    return _totp_fernet(settings.ADMIN_TOTP_ENCRYPTION_KEY).encrypt(secret.encode()).decode('ascii')


def _decrypt_totp_secret(encrypted_secret):
    key_candidates = [
        settings.ADMIN_TOTP_ENCRYPTION_KEY,
        settings.SECRET_KEY,
        *getattr(settings, 'ADMIN_TOTP_ENCRYPTION_KEY_FALLBACKS', []),
        *getattr(settings, 'SECRET_KEY_FALLBACKS', []),
    ]
    for secret_key in key_candidates:
        try:
            return _totp_fernet(secret_key).decrypt(encrypted_secret.encode('ascii')).decode('ascii')
        except InvalidToken:
            continue
    raise ValueError('Unable to decrypt the admin authenticator secret.')


def _send_security_email(recipient, subject, template, context):
    api_key = getattr(settings, 'RESEND_API_KEY', '')
    if not api_key:
        raise EmailDeliveryError('Resend is not configured on this server.')

    html = render_to_string(template, context)
    text = strip_tags(html).strip()
    try:
        response = requests.post(
            'https://api.resend.com/emails',
            headers={'Authorization': f'Bearer {api_key}', 'Content-Type': 'application/json'},
            json={
                'from': settings.RESEND_FROM_EMAIL,
                'to': [recipient],
                'subject': subject,
                'html': html,
                'text': text,
            },
            timeout=10,
        )
    except requests.RequestException as exc:
        raise EmailDeliveryError(f'Resend request failed ({type(exc).__name__}).') from exc
    if not response.ok:
        raise EmailDeliveryError(f'Resend returned HTTP {response.status_code}.')


def send_admin_account_invitation(user, request):
    uid = urlsafe_base64_encode(force_bytes(user.pk))
    token = default_token_generator.make_token(user)
    setup_url = request.build_absolute_uri(
        reverse('admin-password-reset-confirm', kwargs={'uidb64': uid, 'token': token})
    )
    _send_security_email(
        user.email,
        'Complete your Space Park Admin account setup',
        'emails/admin_account_invitation.html',
        {
            'user': user,
            'setup_url': setup_url,
            'expires_hours': 24,
            'year': timezone.now().year,
        },
    )


def _send_email_otp(user, recipient):
    lock_key = _otp_lock_key(user)
    if cache.get(lock_key):
        raise EmailDeliveryError('Too many incorrect codes. Try again later.')

    resend_key = f'admin-email-otp-resend:{user.pk}'
    resend_expires_at = time.time() + OTP_RESEND_SECONDS
    if not cache.add(resend_key, resend_expires_at, timeout=OTP_RESEND_SECONDS):
        cached_expiry = cache.get(resend_key)
        remaining = (
            int(cached_expiry - time.time())
            if isinstance(cached_expiry, (int, float))
            else cache.ttl(resend_key) if hasattr(cache, 'ttl') else OTP_RESEND_SECONDS
        )
        raise OTPResendTooSoon(max(1, remaining or OTP_RESEND_SECONDS))

    code = f'{secrets.randbelow(1_000_000):06d}'
    expires_at = timezone.now() + timedelta(seconds=OTP_TTL_SECONDS)
    record = {
        'digest': _otp_digest(user, code),
        'email': recipient,
        'expires_at': expires_at.timestamp(),
        'attempts': 0,
    }
    cache.set(_otp_cache_key(user), record, timeout=OTP_TTL_SECONDS)
    try:
        _send_security_email(
            recipient,
            'Your Space Park Admin sign-in code',
            'emails/admin_otp.html',
            {
                'code': code,
                'expires_minutes': OTP_TTL_SECONDS // 60,
                'year': timezone.now().year,
            },
        )
    except EmailDeliveryError:
        cache.delete(_otp_cache_key(user))
        cache.delete(resend_key)
        raise
    return expires_at


def _verify_email_otp(user, code):
    if cache.get(_otp_lock_key(user)):
        return False, 'locked'

    record = cache.get(_otp_cache_key(user))
    if not record or record['expires_at'] <= time.time():
        cache.delete(_otp_cache_key(user))
        return False, 'expired'
    if not hmac.compare_digest(record['digest'], _otp_digest(user, code)):
        record['attempts'] += 1
        if record['attempts'] >= OTP_MAX_ATTEMPTS:
            cache.set(_otp_lock_key(user), True, timeout=300)
            cache.delete(_otp_cache_key(user))
            return False, 'locked'
        cache.set(
            _otp_cache_key(user),
            record,
            timeout=max(1, int(record['expires_at'] - time.time())),
        )
        return False, 'invalid'

    cache.delete(_otp_cache_key(user))
    cache.delete(f'admin-email-otp-resend:{user.pk}')
    return True, record['email']


def _new_totp_secret():
    return base64.b32encode(secrets.token_bytes(20)).decode('ascii').rstrip('=')


def _totp_code(secret, timestamp=None):
    timestamp = time.time() if timestamp is None else timestamp
    counter = int(timestamp // 30)
    key = base64.b32decode(secret + '=' * (-len(secret) % 8))
    digest = hmac.new(key, counter.to_bytes(8, 'big'), hashlib.sha1).digest()
    offset = digest[-1] & 0x0F
    value = int.from_bytes(digest[offset:offset + 4], 'big') & 0x7FFFFFFF
    return f'{value % 1_000_000:06d}'


def _matching_totp_counter(secret, code):
    if len(code) != 6 or not code.isdigit():
        return None
    current_counter = int(time.time() // 30)
    for counter in (current_counter - 1, current_counter, current_counter + 1):
        expected = _totp_code(secret, counter * 30)
        if hmac.compare_digest(expected, code):
            return counter
    return None


def _accept_totp_counter(user, counter):
    updated = User.objects.filter(pk=user.pk).filter(
        Q(admin_totp_last_counter__isnull=True)
        | Q(admin_totp_last_counter__lt=counter)
    ).update(admin_totp_last_counter=counter)
    if updated:
        user.admin_totp_last_counter = counter
    return bool(updated)


def _totp_provisioning_uri(user, secret):
    account = quote(user.email or str(user.phone), safe='')
    issuer = quote('Space Park Admin', safe='')
    return f'otpauth://totp/{issuer}:{account}?secret={secret}&issuer={issuer}&digits=6&period=30'


def _totp_qr_data_uri(uri):
    image = qrcode.make(uri)
    output = io.BytesIO()
    image.save(output, format='PNG')
    return 'data:image/png;base64,' + base64.b64encode(output.getvalue()).decode('ascii')


def _complete_login(request, user):
    _clear_pending_auth(request)
    login(request, user)
    messages.success(request, 'You are securely signed in.')
    return HttpResponseRedirect(_safe_next_url(request))


def _begin_login_mfa(request, user):
    _begin_pending_auth(request, user)
    if not user.admin_email_otp_enabled and not user.admin_totp_secret:
        return redirect('admin-mfa-setup')
    if user.admin_email_otp_enabled and not user.admin_totp_secret:
        try:
            expires_at = _send_email_otp(user, user.email)
            request.session[MFA_PENDING_EMAIL] = user.email
            request.session['admin_mfa_otp_expires'] = expires_at.timestamp()
            request.session[MFA_METHOD] = 'email'
        except OTPResendTooSoon as exc:
            record = cache.get(_otp_cache_key(user))
            request.session[MFA_PENDING_EMAIL] = user.email
            request.session['admin_mfa_otp_expires'] = record['expires_at'] if record else 0
            request.session[MFA_METHOD] = 'email'
            messages.info(request, f'A sign-in code was already sent. You can request another in {exc.retry_after} seconds.')
        except EmailDeliveryError as exc:
            logger.warning('Admin sign-in code delivery failed: %s', exc)
            messages.error(request, 'We could not send a sign-in code. Please try again later.')
    return redirect('admin-mfa-challenge')


class LoginView(View):
    def get(self, request):
        if request.user.is_authenticated:
            return redirect('dashboard')
        return render(request, 'auth/login.html', {'next': request.GET.get('next', '')})

    def post(self, request):
        user = authenticate(
            request,
            username=request.POST.get('username', '').strip(),
            password=request.POST.get('password', ''),
        )
        if _is_portal_user(user):
            request.session['admin_mfa_next'] = request.POST.get('next', '')
            return _begin_login_mfa(request, user)

        messages.error(request, 'Invalid credentials or insufficient permissions.')
        return render(request, 'auth/login.html', {'next': request.POST.get('next', '')})


@method_decorator(never_cache, name='dispatch')
class AdminMFASetupView(View):
    def get(self, request):
        user = _user_for_pending_request(request)
        if not user:
            messages.info(request, 'Sign in with your password to set up admin verification.')
            return redirect('login')
        secret = request.session.get(TOTP_SETUP_SECRET)
        provisioning_uri = qr_data_uri = None
        if secret:
            provisioning_uri = _totp_provisioning_uri(user, secret)
            qr_data_uri = _totp_qr_data_uri(provisioning_uri)
        return render(request, 'auth/mfa_setup.html', {
            'user': user,
            'totp_secret': secret,
            'provisioning_uri': provisioning_uri,
            'qr_data_uri': qr_data_uri,
            'pending_email': request.session.get(MFA_PENDING_EMAIL, ''),
            'otp_expires': request.session.get('admin_mfa_otp_expires', 0),
        })

    def post(self, request):
        user = _user_for_pending_request(request)
        if not user:
            messages.error(request, 'Your setup session expired. Sign in again.')
            return redirect('login')

        action = request.POST.get('action')
        if action == 'start_email':
            try:
                email = forms.EmailField().clean(request.POST.get('email', '').strip())
            except ValidationError as exc:
                messages.error(request, exc.messages[0])
                return redirect('admin-mfa-setup')
            try:
                expires_at = _send_email_otp(user, email)
            except OTPResendTooSoon as exc:
                record = cache.get(_otp_cache_key(user))
                if record:
                    request.session[MFA_PENDING_EMAIL] = record['email']
                    request.session['admin_mfa_otp_expires'] = record['expires_at']
                messages.warning(request, f'Please wait {exc.retry_after} seconds before requesting another code.')
            except EmailDeliveryError as exc:
                logger.warning('Admin MFA enrollment email failed: %s', exc)
                messages.error(request, 'We could not send a verification code. Please try again later.')
            else:
                request.session[MFA_PENDING_EMAIL] = email
                request.session['admin_mfa_otp_expires'] = expires_at.timestamp()
                messages.success(request, 'A verification code has been sent. It expires in 10 minutes.')
            return redirect('admin-mfa-setup')

        if action == 'verify_email':
            valid, result = _verify_email_otp(user, request.POST.get('code', '').strip())
            if not valid:
                messages.error(request, {
                    'expired': 'That code expired. Request a new one.',
                    'locked': 'Too many incorrect codes. Try again in five minutes.',
                    'invalid': 'That code is not valid. Check it and try again.',
                }[result])
                return redirect('admin-mfa-setup')
            user.email = result
            user.admin_email_otp_enabled = True
            user.save(update_fields=['email', 'admin_email_otp_enabled'])
            return _complete_login(request, user)

        if action == 'start_totp':
            request.session[TOTP_SETUP_SECRET] = _new_totp_secret()
            return redirect('admin-mfa-setup')

        if action == 'verify_totp':
            secret = request.session.get(TOTP_SETUP_SECRET, '')
            code = request.POST.get('code', '').strip()
            counter = _matching_totp_counter(secret, code) if secret else None
            if counter is None:
                messages.error(request, 'That authenticator code is not valid. Check your device and try again.')
                return redirect('admin-mfa-setup')
            if not _accept_totp_counter(user, counter):
                messages.error(request, 'That authenticator code was already used. Wait for the next code and try again.')
                return redirect('admin-mfa-setup')
            user.admin_totp_secret = _encrypt_totp_secret(secret)
            user.save(update_fields=['admin_totp_secret', 'updated_at'])
            return _complete_login(request, user)

        messages.error(request, 'Choose an available verification method.')
        return redirect('admin-mfa-setup')


@method_decorator(never_cache, name='dispatch')
class AdminMFAChallengeView(View):
    def get(self, request):
        user = _user_for_pending_request(request)
        if not user:
            messages.info(request, 'Your verification session expired. Sign in again.')
            return redirect('login')
        if not user.admin_email_otp_enabled and not user.admin_totp_secret:
            return redirect('admin-mfa-setup')
        expires_at = request.session.get('admin_mfa_otp_expires', 0)
        remaining = max(0, int(expires_at - time.time())) if expires_at else 0
        selected_method = request.session.get(
            MFA_METHOD,
            'totp' if user.admin_totp_secret else 'email',
        )
        return render(request, 'auth/mfa_challenge.html', {
            'user': user,
            'email_enabled': user.admin_email_otp_enabled,
            'totp_enabled': bool(user.admin_totp_secret),
            'selected_method': selected_method,
            'otp_sent': bool(request.session.get(MFA_PENDING_EMAIL)),
            'masked_email': _mask_email(request.session.get(MFA_PENDING_EMAIL) or user.email),
            'otp_expires_at': int(expires_at * 1000) if expires_at else 0,
            'otp_remaining': remaining,
        })

    def post(self, request):
        user = _user_for_pending_request(request)
        if not user:
            messages.error(request, 'Your verification session expired. Sign in again.')
            return redirect('login')

        action = request.POST.get('action')
        if action == 'setup_totp' and not user.admin_totp_secret:
            request.session[TOTP_SETUP_SECRET] = _new_totp_secret()
            return redirect('admin-mfa-setup')
        if action == 'use_totp' and user.admin_totp_secret:
            request.session[MFA_METHOD] = 'totp'
            return redirect('admin-mfa-challenge')
        if action == 'send_email' and user.admin_email_otp_enabled:
            request.session[MFA_METHOD] = 'email'
            try:
                expires_at = _send_email_otp(user, user.email)
            except OTPResendTooSoon as exc:
                record = cache.get(_otp_cache_key(user))
                if record:
                    request.session[MFA_PENDING_EMAIL] = record['email']
                    request.session['admin_mfa_otp_expires'] = record['expires_at']
                messages.warning(request, f'Please wait {exc.retry_after} seconds before requesting another code.')
            except EmailDeliveryError as exc:
                logger.warning('Admin sign-in code delivery failed: %s', exc)
                messages.error(request, 'We could not send a sign-in code. Please try again later.')
            else:
                request.session[MFA_PENDING_EMAIL] = user.email
                request.session['admin_mfa_otp_expires'] = expires_at.timestamp()
                messages.success(request, 'A verification code was sent. It expires in 10 minutes.')
            return redirect('admin-mfa-challenge')

        method = request.POST.get('method')
        code = request.POST.get('code', '').strip()
        if method == 'email' and user.admin_email_otp_enabled:
            valid, result = _verify_email_otp(user, code)
            if not valid:
                messages.error(request, {
                    'expired': 'That code expired. Request a new one.',
                    'locked': 'Too many incorrect codes. Try again in five minutes.',
                    'invalid': 'That code is not valid. Check it and try again.',
                }[result])
                return redirect('admin-mfa-challenge')
        elif method == 'totp' and user.admin_totp_secret:
            if cache.get(_otp_lock_key(user)):
                messages.error(request, 'Too many incorrect codes. Try again in five minutes.')
                return redirect('admin-mfa-challenge')
            counter = _matching_totp_counter(_decrypt_totp_secret(user.admin_totp_secret), code)
            if counter is None:
                attempts_key = f'admin-totp-attempts:{user.pk}'
                attempts = cache.get(attempts_key, 0) + 1
                if attempts >= OTP_MAX_ATTEMPTS:
                    cache.set(_otp_lock_key(user), True, timeout=300)
                    cache.delete(attempts_key)
                else:
                    cache.set(attempts_key, attempts, timeout=300)
                messages.error(request, 'That authenticator code is not valid. Check your device and try again.')
                return redirect('admin-mfa-challenge')
            if not _accept_totp_counter(user, counter):
                messages.error(request, 'That authenticator code was already used. Wait for the next code and try again.')
                return redirect('admin-mfa-challenge')
            cache.delete(f'admin-totp-attempts:{user.pk}')
        else:
            messages.error(request, 'Choose a verification method and enter its code.')
            return redirect('admin-mfa-challenge')

        return _complete_login(request, user)


def _mask_email(email):
    if not email or '@' not in email:
        return ''
    local, domain = email.rsplit('@', 1)
    visible = local[:1]
    return f'{visible}{"*" * max(2, len(local) - 1)}@{domain}'


class AdminPasswordResetRequestView(View):
    def get(self, request):
        return render(request, 'auth/password_reset_request.html')

    def post(self, request):
        try:
            email = forms.EmailField().clean(request.POST.get('email', '').strip())
        except ValidationError:
            messages.error(request, 'Enter a valid email address.')
            return render(request, 'auth/password_reset_request.html')

        user = User.objects.filter(
            Q(role__in=(UserRole.ADMIN, UserRole.OFFICER)) | Q(is_superuser=True),
            email__iexact=email,
            is_active=True,
        ).first()
        if user:
            uid = urlsafe_base64_encode(force_bytes(user.pk))
            token = default_token_generator.make_token(user)
            reset_url = request.build_absolute_uri(
                reverse('admin-password-reset-confirm', kwargs={'uidb64': uid, 'token': token})
            )
            try:
                _send_security_email(
                    user.email,
                    'Reset your Space Park Admin password',
                    'emails/admin_password_reset.html',
                    {
                        'user': user,
                        'reset_url': reset_url,
                        'expires_hours': 24,
                        'year': timezone.now().year,
                    },
                )
            except EmailDeliveryError as exc:
                logger.warning('Admin password reset email failed: %s', exc)
        return redirect('admin-password-reset-sent')


class AdminPasswordResetSentView(TemplateView):
    template_name = 'auth/password_reset_sent.html'


@method_decorator(never_cache, name='dispatch')
class AdminPasswordResetConfirmView(View):
    def get_user(self, uidb64):
        try:
            uid = force_str(urlsafe_base64_decode(uidb64))
            user = User.objects.filter(pk=uid, is_active=True).first()
        except (TypeError, ValueError, OverflowError, ValidationError):
            return None
        return user if _is_portal_user(user) else None

    def get(self, request, uidb64, token):
        user = self.get_user(uidb64)
        valid_link = bool(user and default_token_generator.check_token(user, token))
        return render(request, 'auth/password_reset_confirm.html', {'valid_link': valid_link})

    def post(self, request, uidb64, token):
        user = self.get_user(uidb64)
        if not user or not default_token_generator.check_token(user, token):
            messages.error(request, 'This password reset link is invalid or has expired.')
            return render(request, 'auth/password_reset_confirm.html', {'valid_link': False})

        password = request.POST.get('password', '')
        confirmation = request.POST.get('password_confirm', '')
        if password != confirmation:
            messages.error(request, 'The passwords do not match.')
            return render(request, 'auth/password_reset_confirm.html', {'valid_link': True})
        try:
            validate_password(password, user)
        except ValidationError as exc:
            for error in exc.messages:
                messages.error(request, error)
            return render(request, 'auth/password_reset_confirm.html', {'valid_link': True})

        user.set_password(password)
        user.save(update_fields=['password'])
        cache.delete(_otp_cache_key(user))
        _clear_pending_auth(request)
        messages.success(request, 'Your password has been reset. Sign in with your new password.')
        return redirect('login')
