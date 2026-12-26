from decimal import Decimal
import re
import time
from uuid import uuid4
from urllib.parse import urlparse

from django.core.cache import cache
from django.test import TestCase, override_settings
from django.urls import resolve, reverse
from django.utils import timezone
from unittest.mock import Mock, patch

from apps.accounts.models import User, Vehicle, Wallet
from apps.common.models import Country, set_current_country
from apps.common.forms import UserAdminChangeForm, UserAdminCreateForm
from apps.common.constants import TransactionStatus, UserRole, ViolationType
from apps.enforcement.models import GuestParkingSession, OfficerLog, Violation
from apps.notifications.models import ChatConversation, ChatMessage
from apps.parking.models import ParkingSession, Zone
from apps.payments.models import PaymentMethod, Refund, Transaction, WalletTransaction


@override_settings(CACHES={
    'default': {
        'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
    },
}, LANGUAGE_CODE='en', LANGUAGES=(('en', 'English'),))
class AdminWorkflowTests(TestCase):
    def setUp(self):
        self.admin = User.objects.create_user(
            phone='+256700000001',
            password='test-password',
            first_name='Dashboard',
            last_name='Admin',
            role=UserRole.ADMIN,
        )
        self.driver = User.objects.create_user(
            phone='+256700000002',
            password='test-password',
            first_name='Parking',
            last_name='Driver',
            role=UserRole.DRIVER,
        )
        self.client.force_login(self.admin)

    def make_zone(self, **overrides):
        values = {
            'name': 'Central Zone',
            'hourly_rate': Decimal('10.00'),
            'latitude': Decimal('0.313600'),
            'longitude': Decimal('32.581100'),
            'total_slots': 1,
            'country': self.admin.country,
        }
        values.update(overrides)
        return Zone.objects.create(**values)

    def test_refund_request_is_pending_and_cannot_exceed_remaining_amount(self):
        payment_method = PaymentMethod.objects.create(
            user=self.driver,
            card_last_four='4242',
            card_brand='Visa',
        )
        transaction = Transaction.objects.create(
            user=self.driver,
            amount=Decimal('50.00'),
            payment_method=payment_method,
            idempotency_key=str(uuid4()),
            status=TransactionStatus.COMPLETED,
        )

        response = self.client.post(reverse('refund-request'), {
            'transaction_id': str(transaction.pk),
            'amount': '30.00',
            'reason': 'customer_request',
        })

        self.assertRedirects(response, reverse('refund-list'))
        refund = Refund.objects.get(original_transaction=transaction)
        self.assertEqual(refund.status, TransactionStatus.PENDING)
        self.assertEqual(transaction.status, TransactionStatus.COMPLETED)

        self.client.post(reverse('refund-request'), {
            'transaction_id': str(transaction.pk),
            'amount': '30.00',
            'reason': 'customer_request',
        })
        self.assertEqual(Refund.objects.filter(original_transaction=transaction).count(), 1)

    def test_wallet_fine_collection_requires_sufficient_balance(self):
        zone = self.make_zone()
        vehicle = Vehicle.objects.create(
            user=self.driver,
            license_plate='ABC123',
        )
        violation = Violation.objects.create(
            vehicle=vehicle,
            zone=zone,
            officer=self.admin,
            violation_type=ViolationType.NO_PAYMENT,
            description='No active parking session.',
            fine_amount=Decimal('25.00'),
            latitude=zone.latitude,
            longitude=zone.longitude,
        )

        response = self.client.post(
            reverse('violation-mark-paid', kwargs={'pk': violation.pk})
        )

        violation.refresh_from_db()
        self.driver.refresh_from_db()
        self.assertRedirects(
            response,
            reverse('violation-detail', kwargs={'pk': violation.pk}),
        )
        self.assertFalse(violation.is_paid)
        self.assertEqual(self.driver.wallet_balance_legacy, Decimal('0.00'))
        self.assertFalse(WalletTransaction.objects.filter(user=self.driver).exists())

    def test_guest_session_end_keeps_payment_pending(self):
        zone = self.make_zone()
        slot = zone.slots.first()
        guest_session = GuestParkingSession.objects.create(
            license_plate='GUEST123',
            driver_name='Guest Driver',
            zone=zone,
            parking_slot=slot,
            officer=self.admin,
            country=zone.country,
            start_time=timezone.now() - timezone.timedelta(minutes=20),
            planned_end_time=timezone.now() + timezone.timedelta(minutes=40),
            estimated_cost=Decimal('10.00'),
            payment_status='pending',
            status='active',
        )
        self.assertTrue(GuestParkingSession.objects.filter(pk=guest_session.pk).exists())

        response = self.client.post(
            reverse('guest-session-end', kwargs={'pk': guest_session.pk})
        )

        guest_session.refresh_from_db()
        self.assertRedirects(response, reverse('guest-session-list'))
        self.assertEqual(guest_session.status, 'ended')
        self.assertEqual(guest_session.payment_status, 'pending')
        self.assertIsNotNone(guest_session.final_cost)

    def test_support_reply_is_persisted_and_conversation_reopened(self):
        conversation = ChatConversation.objects.create(
            user=self.driver,
            subject='Parking payment help',
            status='resolved',
        )

        response = self.client.post(
            reverse('chat-detail', kwargs={'pk': conversation.pk}),
            {'content': 'We have reviewed the payment record.'},
        )

        conversation.refresh_from_db()
        self.assertRedirects(
            response,
            reverse('chat-detail', kwargs={'pk': conversation.pk}),
        )
        self.assertEqual(conversation.status, 'in_progress')
        self.assertEqual(
            ChatMessage.objects.filter(
                conversation=conversation,
                sender=self.admin,
                content='We have reviewed the payment record.',
            ).count(),
            1,
        )


@override_settings(
    CACHES={'default': {'BACKEND': 'django.core.cache.backends.locmem.LocMemCache'}},
    LANGUAGE_CODE='en',
    LANGUAGES=(('en', 'English'),),
)
class UserAdminDashboardTests(TestCase):
    def setUp(self):
        self.admin = User.objects.create_user(
            phone='+256700000011',
            password='test-password',
            first_name='Dashboard',
            last_name='Admin',
            role=UserRole.ADMIN,
        )
        self.driver = User.objects.create_user(
            phone='+256700000012',
            password='test-password',
            first_name='Parking',
            last_name='Driver',
            role=UserRole.DRIVER,
        )
        self.client.force_login(self.admin)

    def test_user_detail_displays_account_and_activity_summary(self):
        Vehicle.objects.create(user=self.driver, license_plate='DETAIL123')
        response = self.client.get(reverse('user-detail', kwargs={'pk': self.driver.pk}))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, self.driver.full_name)
        self.assertContains(response, 'DETAIL123')
        self.assertContains(response, 'Parking sessions')
        self.assertContains(response, 'Account controls')

    def test_superuser_can_open_admin_detail_outside_active_country_scope(self):
        other_country = Country.objects.create(
            name='Cross Scope Admin Country',
            iso_code='CS',
            currency='EUR',
            currency_symbol='€',
            phone_code='+996',
        )
        scoped_country = Country.objects.create(
            name='Scoped Superuser Country',
            iso_code='SU',
            currency='UGX',
            currency_symbol='UGX',
            phone_code='+995',
        )
        root_admin = User.objects.create_superuser(
            phone='+256700000105',
            password='root-admin-test-password',
            first_name='Root',
            last_name='Admin',
            email='root@example.com',
        )
        invited_admin = User.objects.create_user(
            phone='+256700000106',
            password=None,
            first_name='Invited',
            last_name='Admin',
            email='invited@example.com',
            role=UserRole.ADMIN,
            country=other_country,
        )
        self.client.force_login(root_admin)
        session = self.client.session
        session['selected_country_id'] = str(scoped_country.pk)
        session.save()

        response = self.client.get(reverse('user-detail', kwargs={'pk': invited_admin.pk}))

        self.assertEqual(response.status_code, 200)

    def test_user_detail_shows_each_wallet_balance_in_its_currency(self):
        euro_country = Country.objects.create(
            name='Euro Wallet Country',
            iso_code='EU',
            currency='EUR',
            currency_symbol='€',
            phone_code='+111',
        )
        kenya_country = Country.objects.create(
            name='Kenya Wallet Country',
            iso_code='KE',
            currency='KES',
            currency_symbol='KSh',
            phone_code='+112',
        )
        Wallet.all_objects.create(
            user=self.driver,
            country=euro_country,
            balance=Decimal('123.45'),
        )
        Wallet.all_objects.create(
            user=self.driver,
            country=kenya_country,
            balance=Decimal('67.89'),
        )

        response = self.client.get(reverse('user-detail', kwargs={'pk': self.driver.pk}))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'EUR 123.45')
        self.assertContains(response, 'KES 67.89')

    def test_country_scope_is_searchable_and_theme_toggle_is_removed(self):
        Country.objects.create(
            name='Searchable Country',
            iso_code='SC',
            currency='EUR',
            currency_symbol='€',
            phone_code='+113',
        )
        cache.delete('available_countries')

        response = self.client.get(reverse('user-list'))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'countryScopeOptions')
        self.assertContains(response, 'Searchable Country (SC)')
        self.assertContains(response, 'All countries')
        self.assertNotContains(response, 'data-theme-toggle')

        self.client.logout()
        login_response = self.client.get(reverse('login'))
        self.assertEqual(login_response.status_code, 200)
        self.assertNotContains(login_response, 'data-theme-toggle')

    def test_all_country_scope_overrides_the_admin_default_country(self):
        admin_country = Country.objects.create(
            name='Admin Home Country',
            iso_code='AH',
            currency='UGX',
            currency_symbol='USh',
            phone_code='+114',
        )
        other_country = Country.objects.create(
            name='Other Scope Country',
            iso_code='OS',
            currency='EUR',
            currency_symbol='€',
            phone_code='+115',
        )
        self.admin.country = admin_country
        self.admin.save(update_fields=['country'])
        zone = Zone.objects.create(
            name='Other Country Scope Zone',
            hourly_rate=Decimal('10.00'),
            latitude=Decimal('0.313600'),
            longitude=Decimal('32.581100'),
            total_slots=1,
            country=other_country,
        )
        ParkingSession.objects.create(
            vehicle=Vehicle.objects.create(user=self.driver, license_plate='SCOPE123'),
            zone=zone,
            planned_end_time=timezone.now() + timezone.timedelta(hours=1),
            estimated_cost=Decimal('10.00'),
        )

        switch_response = self.client.post(
            reverse('switch-country'),
            {'country_id': '', 'next': reverse('session-list')},
        )
        response = self.client.get(reverse('session-list'))

        self.assertRedirects(switch_response, reverse('session-list'))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Other Country Scope Zone')
        self.assertTrue(self.client.session['all_countries_scope'])

    def test_session_and_officer_log_dates_are_rendered_not_template_text(self):
        zone = Zone.objects.create(
            name='Session Date Zone',
            hourly_rate=Decimal('10.00'),
            latitude=Decimal('0.313600'),
            longitude=Decimal('32.581100'),
            total_slots=1,
        )
        vehicle = Vehicle.objects.create(user=self.driver, license_plate='DATE123')
        ParkingSession.objects.create(
            vehicle=vehicle,
            zone=zone,
            planned_end_time=timezone.now() + timezone.timedelta(hours=1),
            estimated_cost=Decimal('10.00'),
        )
        OfficerLog.objects.create(
            officer=self.admin,
            action='session_test',
            details={'message': 'Rendered timestamp check'},
        )

        sessions_response = self.client.get(reverse('session-list'))
        logs_response = self.client.get(reverse('officer-logs'))

        self.assertEqual(sessions_response.status_code, 200)
        self.assertEqual(logs_response.status_code, 200)
        self.assertNotContains(sessions_response, '{{ time')
        self.assertNotContains(logs_response, '{{ log.created_at')

    def test_session_revenue_is_grouped_by_currency_in_all_country_scope(self):
        euro_country = Country.objects.create(
            name='Session Revenue Europe',
            iso_code='SE',
            currency='EUR',
            currency_symbol='€',
            phone_code='+116',
        )
        kenya_country = Country.objects.create(
            name='Session Revenue Kenya',
            iso_code='SK',
            currency='KES',
            currency_symbol='KSh',
            phone_code='+117',
        )
        payment_method = PaymentMethod.objects.create(
            user=self.driver,
            card_last_four='4242',
            card_brand='Visa',
        )
        Transaction.all_objects.create(
            user=self.driver,
            country=euro_country,
            amount=Decimal('12.34'),
            payment_method=payment_method,
            idempotency_key=str(uuid4()),
            status=TransactionStatus.COMPLETED,
        )
        Transaction.all_objects.create(
            user=self.driver,
            country=kenya_country,
            amount=Decimal('56.78'),
            payment_method=payment_method,
            idempotency_key=str(uuid4()),
            status=TransactionStatus.COMPLETED,
        )
        session = self.client.session
        session['all_countries_scope'] = True
        session.save()

        response = self.client.get(reverse('session-list'))

        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'EUR 12.34')
        self.assertContains(response, 'KES 56.78')
        self.assertNotContains(response, 'UGX 69.12')

    def test_zone_live_status_returns_zone_timezone(self):
        country = Country.objects.create(
            name='Timezone Test',
            iso_code='TT',
            currency='EUR',
            currency_symbol='EUR',
            phone_code='+999',
            timezone='Europe/Berlin',
        )
        zone = Zone.objects.create(
            name='Timezone Zone',
            hourly_rate=Decimal('10.00'),
            latitude=Decimal('0.313600'),
            longitude=Decimal('32.581100'),
            total_slots=1,
            country=country,
        )

        response = self.client.get(
            reverse('zone-live-status-ajax', kwargs={'zone_id': zone.pk}),
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()['time_zone'], 'Europe/Berlin')

    def test_zone_live_status_includes_guest_sessions(self):
        zone = Zone.objects.create(
            name='Guest Live Status Zone',
            hourly_rate=Decimal('10.00'),
            latitude=Decimal('0.313600'),
            longitude=Decimal('32.581100'),
            total_slots=0,
        )
        ParkingSession.objects.create(
            zone=zone,
            guest_license_plate='GUEST123',
            planned_end_time=timezone.now() + timezone.timedelta(hours=1),
            estimated_cost=Decimal('10.00'),
        )

        response = self.client.get(
            reverse('zone-live-status-ajax', kwargs={'zone_id': zone.pk}),
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()['active_sessions'], 1)
        self.assertEqual(response.json()['active_sessions_list'][0]['vehicle'], 'GUEST123')
        self.assertEqual(response.json()['slots'][0]['vehicle'], 'GUEST123')

    def test_zone_live_status_returns_json_error_for_missing_zone(self):
        response = self.client.get(
            reverse('zone-live-status-ajax', kwargs={'zone_id': uuid4()}),
        )

        self.assertEqual(response.status_code, 404)
        self.assertEqual(response.json(), {'error': 'Zone not found'})

    def test_account_action_verifies_target_but_prevents_self_deactivation(self):
        response = self.client.post(
            reverse('user-account-action', kwargs={'pk': self.driver.pk}),
            {'action': 'verify'},
        )
        self.driver.refresh_from_db()
        self.assertRedirects(response, reverse('user-detail', kwargs={'pk': self.driver.pk}))
        self.assertTrue(self.driver.is_verified)
        self.assertTrue(OfficerLog.objects.filter(
            officer=self.admin,
            action='user_verify',
            details__user_id=str(self.driver.pk),
        ).exists())

        response = self.client.post(
            reverse('user-account-action', kwargs={'pk': self.admin.pk}),
            {'action': 'deactivate'},
        )
        self.admin.refresh_from_db()
        self.assertRedirects(response, reverse('user-detail', kwargs={'pk': self.admin.pk}))
        self.assertTrue(self.admin.is_active)

    def test_non_superuser_cannot_change_admin_account_status(self):
        protected_admin = User.objects.create_user(
            phone='+256700000014',
            password='test-password',
            first_name='Protected',
            last_name='Admin',
            role=UserRole.ADMIN,
        )

        response = self.client.post(
            reverse('user-account-action', kwargs={'pk': protected_admin.pk}),
            {'action': 'deactivate'},
        )
        self.assertEqual(response.status_code, 403)

    def test_staff_wallet_topup_creates_balance_and_audit_ledger(self):
        self.admin.is_staff = True
        self.admin.save(update_fields=['is_staff', 'updated_at'])

        response = self.client.post(
            reverse('user-account-action', kwargs={'pk': self.driver.pk}),
            {'action': 'topup'},
        )

        self.driver.refresh_from_db()
        self.assertRedirects(response, reverse('user-detail', kwargs={'pk': self.driver.pk}))
        self.assertEqual(self.driver.wallet_balance_legacy, Decimal('10000.00'))
        self.assertTrue(WalletTransaction.objects.filter(
            user=self.driver,
            transaction_type='topup',
            amount=Decimal('10000.00'),
        ).exists())
        self.assertTrue(OfficerLog.objects.filter(
            officer=self.admin,
            action='user_wallet_topup',
            details__user_id=str(self.driver.pk),
        ).exists())

    def test_staff_wallet_topup_uses_target_country_outside_active_country_scope(self):
        target_country = Country.objects.create(
            name='Wallet Target',
            iso_code='ZZ',
            currency='UGX',
            currency_symbol='UGX',
            phone_code='+999',
        )
        active_country = Country.objects.create(
            name='Wallet Context',
            iso_code='YY',
            currency='KES',
            currency_symbol='KSh',
            phone_code='+998',
        )
        self.driver.country = target_country
        self.driver.save(update_fields=['country'])
        set_current_country(active_country)
        self.addCleanup(set_current_country, None)
        self.admin.is_staff = True
        self.admin.save(update_fields=['is_staff', 'updated_at'])

        response = self.client.post(
            reverse('user-account-action', kwargs={'pk': self.driver.pk}),
            {'action': 'topup'},
        )

        self.assertRedirects(response, reverse('user-detail', kwargs={'pk': self.driver.pk}))
        wallet = Wallet.all_objects.get(user=self.driver, country=target_country)
        self.assertEqual(wallet.balance, Decimal('10000.00'))
        ledger_entry = WalletTransaction.all_objects.get(
            user=self.driver,
            transaction_type='topup',
            amount=Decimal('10000.00'),
        )
        self.assertEqual(ledger_entry.country, target_country)

    def test_non_superuser_change_form_hides_privileged_django_permissions(self):
        form = UserAdminChangeForm(instance=self.driver, requester=self.admin)

        self.assertNotIn('is_staff', form.fields)
        self.assertNotIn('is_superuser', form.fields)

    def test_change_form_prevents_self_deactivation(self):
        form = UserAdminChangeForm(data={
            'phone': str(self.admin.phone),
            'first_name': self.admin.first_name,
            'last_name': self.admin.last_name,
            'email': self.admin.email or '',
            'address': self.admin.address,
            'parking_profile': self.admin.parking_profile,
            'parking_payment_method': self.admin.parking_payment_method,
            'role': self.admin.role,
            'is_active': '',
            'is_verified': '',
            'can_receive_chats': '',
            'assigned_zones': [],
            'app_version': '',
            'device_model': '',
            'device_os': '',
            'last_login_device': '',
            'deletion_requested_at': '',
            'deletion_planned_at': '',
        }, instance=self.admin, requester=self.admin)

        self.assertFalse(form.is_valid())
        self.assertIn('is_active', form.errors)

    def test_admin_user_creation_sets_password_with_django_hash(self):
        form = UserAdminCreateForm(data={
            'phone': '+256700000013',
            'first_name': 'Created',
            'last_name': 'Account',
            'email': '',
            'role': UserRole.DRIVER,
            'is_active': 'on',
            'password1': 'strong-test-password-123!',
            'password2': 'strong-test-password-123!',
        }, requester=self.admin)

        self.assertTrue(form.is_valid(), form.errors)
        created_user = form.save()
        self.assertTrue(created_user.check_password('strong-test-password-123!'))


@override_settings(
    CACHES={
        'default': {
            'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
        },
    },
    RESEND_API_KEY='test-api-key',
    RESEND_FROM_EMAIL='Space Park Admin <park@dsdwallet.com>',
    ADMIN_TOTP_ENCRYPTION_KEY='test-admin-totp-encryption-key',
    PASSWORD_RESET_TIMEOUT=86400,
    LANGUAGE_CODE='en',
    LANGUAGES=(('en', 'English'),),
)
class AdminAuthenticationTests(TestCase):
    def setUp(self):
        cache.clear()
        self.admin = User.objects.create_user(
            phone='+256700000100',
            password='test-password',
            first_name='Portal',
            last_name='Admin',
            email='admin@example.com',
            role=UserRole.ADMIN,
        )
        self.resend_response = Mock(ok=True, status_code=200)

    @staticmethod
    def _code_from_resend(mock_send):
        email_html = mock_send.call_args.kwargs['json']['html']
        match = re.search(r'letter-spacing:8px[^>]*>(\d{6})</span>', email_html)
        if not match:
            raise AssertionError('The rendered verification email did not contain a six-digit code.')
        return match.group(1)

    @patch('apps.common.admin_auth_views.requests.post')
    def test_first_admin_login_requires_email_otp_setup(self, mock_send):
        mock_send.return_value = self.resend_response

        response = self.client.post(reverse('login'), {
            'username': str(self.admin.phone),
            'password': 'test-password',
        })
        self.assertRedirects(response, reverse('admin-mfa-setup'), fetch_redirect_response=False)

        response = self.client.post(reverse('admin-mfa-setup'), {
            'action': 'start_email',
            'email': self.admin.email,
        })
        self.assertRedirects(response, reverse('admin-mfa-setup'), fetch_redirect_response=False)
        response = self.client.get(reverse('admin-mfa-setup'))
        self.assertContains(response, 'data-expiry=')
        self.assertEqual(mock_send.call_args.kwargs['json']['from'], 'Space Park Admin <park@dsdwallet.com>')
        self.assertEqual(mock_send.call_args.kwargs['json']['to'], [self.admin.email])

        code = self._code_from_resend(mock_send)
        response = self.client.post(reverse('admin-mfa-setup'), {
            'action': 'verify_email',
            'code': code,
        })
        self.assertRedirects(response, reverse('dashboard'), fetch_redirect_response=False)
        self.admin.refresh_from_db()
        self.assertTrue(self.admin.admin_email_otp_enabled)
        self.assertTrue(self.client.session.get('_auth_user_id'))

        self.client.post(reverse('logout'))
        response = self.client.post(reverse('login'), {
            'username': str(self.admin.phone),
            'password': 'test-password',
        })
        self.assertRedirects(response, reverse('admin-mfa-challenge'), fetch_redirect_response=False)
        code = self._code_from_resend(mock_send)
        response = self.client.post(reverse('admin-mfa-challenge'), {
            'method': 'email',
            'code': code,
        })
        self.assertRedirects(response, reverse('dashboard'), fetch_redirect_response=False)

    @patch('apps.common.admin_auth_views.requests.post')
    def test_email_otp_expires_and_resend_is_throttled(self, mock_send):
        mock_send.return_value = self.resend_response
        from apps.common.admin_auth_views import (
            OTPResendTooSoon,
            _send_email_otp,
            _verify_email_otp,
        )

        _send_email_otp(self.admin, self.admin.email)
        code = self._code_from_resend(mock_send)
        with self.assertRaises(OTPResendTooSoon):
            _send_email_otp(self.admin, self.admin.email)

        with patch('apps.common.admin_auth_views.time.time', return_value=time.time() + 601):
            valid, result = _verify_email_otp(self.admin, code)
        self.assertFalse(valid)
        self.assertEqual(result, 'expired')

    def test_totp_enrollment_is_required_and_code_cannot_be_replayed(self):
        from django.conf import settings
        from apps.common.admin_auth_views import (
            _accept_totp_counter,
            _decrypt_totp_secret,
            _totp_code,
            _totp_fernet,
        )

        response = self.client.post(reverse('login'), {
            'username': str(self.admin.phone),
            'password': 'test-password',
        })
        self.assertRedirects(response, reverse('admin-mfa-setup'), fetch_redirect_response=False)
        self.client.post(reverse('admin-mfa-setup'), {'action': 'start_totp'})
        response = self.client.get(reverse('admin-mfa-setup'))
        self.assertContains(response, 'data:image/png;base64,')
        secret = self.client.session['admin_totp_setup_secret']
        code = _totp_code(secret)

        response = self.client.post(reverse('admin-mfa-setup'), {
            'action': 'verify_totp',
            'code': code,
        })
        self.assertRedirects(response, reverse('dashboard'), fetch_redirect_response=False)
        self.admin.refresh_from_db()
        self.assertNotEqual(self.admin.admin_totp_secret, secret)
        self.assertEqual(_decrypt_totp_secret(self.admin.admin_totp_secret), secret)
        legacy_secret = _totp_fernet(settings.SECRET_KEY).encrypt(secret.encode()).decode('ascii')
        self.assertEqual(_decrypt_totp_secret(legacy_secret), secret)
        self.assertIsNotNone(self.admin.admin_totp_last_counter)
        self.assertFalse(_accept_totp_counter(self.admin, self.admin.admin_totp_last_counter))

    def test_totp_sign_in_rejects_replayed_code(self):
        from apps.common.admin_auth_views import _encrypt_totp_secret, _new_totp_secret, _totp_code

        secret = _new_totp_secret()
        self.admin.admin_totp_secret = _encrypt_totp_secret(secret)
        self.admin.save(update_fields=['admin_totp_secret', 'updated_at'])
        counter = int(time.time() // 30) + 1
        fixed_time = counter * 30 + 1

        with patch('apps.common.admin_auth_views.time.time', return_value=fixed_time):
            response = self.client.post(reverse('login'), {
                'username': str(self.admin.phone),
                'password': 'test-password',
            })
            self.assertRedirects(response, reverse('admin-mfa-challenge'), fetch_redirect_response=False)
            response = self.client.post(reverse('admin-mfa-challenge'), {
                'method': 'totp',
                'code': _totp_code(secret, fixed_time),
            })
            self.assertRedirects(response, reverse('dashboard'), fetch_redirect_response=False)

            self.client.post(reverse('logout'))
            response = self.client.post(reverse('login'), {
                'username': str(self.admin.phone),
                'password': 'test-password',
            })
            self.assertRedirects(response, reverse('admin-mfa-challenge'), fetch_redirect_response=False)
            response = self.client.post(reverse('admin-mfa-challenge'), {
                'method': 'totp',
                'code': _totp_code(secret, fixed_time),
            })
            self.assertRedirects(response, reverse('admin-mfa-challenge'), fetch_redirect_response=False)

    @patch('apps.common.admin_auth_views.requests.post')
    def test_totp_is_default_when_both_methods_are_enabled(self, mock_send):
        from apps.common.admin_auth_views import _encrypt_totp_secret, _new_totp_secret

        mock_send.return_value = self.resend_response
        self.admin.admin_email_otp_enabled = True
        self.admin.admin_totp_secret = _encrypt_totp_secret(_new_totp_secret())
        self.admin.save(update_fields=['admin_email_otp_enabled', 'admin_totp_secret', 'updated_at'])

        response = self.client.post(reverse('login'), {
            'username': str(self.admin.phone),
            'password': 'test-password',
        })
        self.assertRedirects(response, reverse('admin-mfa-challenge'), fetch_redirect_response=False)
        mock_send.assert_not_called()

        response = self.client.get(reverse('admin-mfa-challenge'))
        self.assertContains(response, 'id="totp-code"')
        self.assertContains(response, 'Use email code instead')
        self.assertNotContains(response, 'id="email-code"')

        response = self.client.post(reverse('admin-mfa-challenge'), {'action': 'send_email'})
        self.assertRedirects(response, reverse('admin-mfa-challenge'), fetch_redirect_response=False)
        code = self._code_from_resend(mock_send)
        response = self.client.get(reverse('admin-mfa-challenge'))
        self.assertContains(response, 'id="email-code"')
        self.assertNotContains(response, 'id="totp-code"')
        self.assertContains(response, 'Use authenticator app instead')

        response = self.client.post(reverse('admin-mfa-challenge'), {
            'method': 'email',
            'code': code,
        })
        self.assertRedirects(response, reverse('dashboard'), fetch_redirect_response=False)

    @patch('apps.common.admin_auth_views.requests.post')
    def test_admin_password_reset_sends_single_use_reset_link(self, mock_send):
        mock_send.return_value = self.resend_response
        response = self.client.post(reverse('admin-password-reset'), {'email': self.admin.email})
        self.assertRedirects(response, reverse('admin-password-reset-sent'), fetch_redirect_response=False)

        email_html = mock_send.call_args.kwargs['json']['html']
        reset_url = re.search(r'href="(https?://[^"]+)"', email_html).group(1)
        reset_path = urlparse(reset_url).path
        match = resolve(reset_path)
        self.assertEqual(match.url_name, 'admin-password-reset-confirm')

        response = self.client.post(reset_path, {
            'password': 'Qw9!Reset-Moonlight-46',
            'password_confirm': 'Qw9!Reset-Moonlight-46',
        })
        self.assertRedirects(response, reverse('login'), fetch_redirect_response=False)
        self.admin.refresh_from_db()
        self.assertTrue(self.admin.check_password('Qw9!Reset-Moonlight-46'))

    @patch('apps.common.admin_auth_views.requests.post')
    def test_password_reset_does_not_reveal_unknown_accounts(self, mock_send):
        response = self.client.post(reverse('admin-password-reset'), {'email': 'unknown@example.com'})
        self.assertRedirects(response, reverse('admin-password-reset-sent'), fetch_redirect_response=False)
        mock_send.assert_not_called()

    @patch('apps.common.admin_auth_views.requests.post')
    def test_admin_creation_emails_username_and_password_setup_link(self, mock_send):
        mock_send.return_value = self.resend_response
        country = Country.objects.create(
            name='Admin Invite Country',
            iso_code='AI',
            currency='UGX',
            currency_symbol='UGX',
            phone_code='+997',
        )
        root_admin = User.objects.create_superuser(
            phone='+256700000101',
            password='root-admin-test-password',
            first_name='Root',
            last_name='Admin',
            email='root@example.com',
        )
        self.client.force_login(root_admin)
        session = self.client.session
        session['selected_country_id'] = str(country.pk)
        session.save()

        create_page = self.client.get(reverse('user-create'))
        self.assertContains(create_page, 'input.disabled = isAdmin;')
        self.assertContains(create_page, 'input.required = !isAdmin;')

        response = self.client.post(reverse('user-create'), {
            'phone': '+256700000102',
            'first_name': 'Invited',
            'last_name': 'Administrator',
            'email': 'invited-admin@example.com',
            'role': UserRole.ADMIN,
            'is_active': 'on',
        })
        invited_admin = User.objects.get(email='invited-admin@example.com')
        self.assertEqual(invited_admin.country, country)
        self.assertRedirects(
            response,
            reverse('user-detail', kwargs={'pk': invited_admin.pk}),
            fetch_redirect_response=False,
        )
        self.assertFalse(invited_admin.has_usable_password())
        self.assertEqual(
            self.client.get(reverse('user-detail', kwargs={'pk': invited_admin.pk})).status_code,
            200,
        )

        email_html = mock_send.call_args.kwargs['json']['html']
        self.assertIn(str(invited_admin.phone), email_html)
        setup_url = re.search(r'href="(https?://[^"]+)"', email_html).group(1)
        setup_path = urlparse(setup_url).path
        self.assertEqual(resolve(setup_path).url_name, 'admin-password-reset-confirm')
        self.assertContains(self.client.get(setup_path), 'Choose a new password')
        self.assertIn('Set your password', email_html)
        self.assertNotIn('Qw9!Reset', email_html)

        password = 'Z8!Nova-Bridge-Quartz-54'
        response = self.client.post(setup_path, {
            'password': password,
            'password_confirm': password,
        })
        self.assertRedirects(response, reverse('login'), fetch_redirect_response=False)
        invited_admin.refresh_from_db()
        self.assertTrue(invited_admin.check_password(password))

        response = self.client.post(reverse('login'), {
            'username': str(invited_admin.phone),
            'password': password,
        })
        self.assertRedirects(response, reverse('admin-mfa-setup'), fetch_redirect_response=False)

    @patch('apps.common.admin_auth_views.requests.post')
    def test_admin_creation_rolls_back_when_invitation_cannot_be_sent(self, mock_send):
        mock_send.return_value = Mock(ok=False, status_code=403)
        root_admin = User.objects.create_superuser(
            phone='+256700000103',
            password='root-admin-test-password',
            first_name='Root',
            last_name='Admin',
            email='root@example.com',
        )
        self.client.force_login(root_admin)

        response = self.client.post(reverse('user-create'), {
            'phone': '+256700000104',
            'first_name': 'No',
            'last_name': 'Invitation',
            'email': 'no-invite@example.com',
            'role': UserRole.ADMIN,
            'is_active': 'on',
        })
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'The account was not created')
        self.assertFalse(User.objects.filter(email='no-invite@example.com').exists())
