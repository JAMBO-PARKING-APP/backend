from django.shortcuts import render, redirect, get_object_or_404
from django.http import Http404
from django.contrib.auth import logout
from django.contrib.auth.decorators import login_required
from django.contrib.auth.mixins import LoginRequiredMixin, UserPassesTestMixin
from django.views.generic import TemplateView, View, ListView, DetailView, CreateView, UpdateView, DeleteView
from django.contrib import messages
from django.core.exceptions import PermissionDenied, ValidationError
from django.conf import settings
from django import forms
from django.utils.translation import gettext as _
from django.urls import reverse, reverse_lazy
from django.http import JsonResponse
from django.http import HttpResponse
from django.template.loader import render_to_string
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework import status
from django.db.models import Q, Count, Sum, Prefetch
from django.db import transaction
from django.db.models.functions import TruncDate
from django.utils import timezone
from django.utils.dateparse import parse_date
from datetime import datetime, timedelta
from decimal import Decimal, InvalidOperation
import csv
import logging
from uuid import UUID
import json
from apps.common.constants import UserRole, CURRENCY_SYMBOLS, DEFAULT_CURRENCY, ParkingStatus, TransactionStatus
from apps.common.utils import truncate_coord, get_user_local_time
from .forms import UserAdminChangeForm, UserAdminCreateForm
from .admin_auth_views import EmailDeliveryError, send_admin_account_invitation
from .models import Country, SystemConfiguration, RegionalModel, get_current_country
from apps.accounts.models import User, Vehicle
from apps.parking.models import Zone, ParkingSlot, ParkingSession, Reservation
from apps.payments.models import Transaction, PaymentMethod, Refund, Invoice, WalletTransaction, PaymentGatewayConfig
from apps.enforcement.models import Violation, ViolationEvidence, GuestParkingSession, OfficerLog, OfficerStatus, QRCodeScan
from apps.rewards.models import LoyaltyAccount, PointTransaction
from apps.notifications.models import NotificationEvent, ChatConversation, ChatMessage
from apps.accounts.models import Wallet


def _active_country_id(request):
    if request.session.get('all_countries_scope'):
        return None
    return request.session.get('selected_country_id') or getattr(get_current_country(), 'pk', None)


class SystemConfigurationForm(forms.ModelForm):
    class Meta:
        model = SystemConfiguration
        fields = [
            'company_name',
            'contact_email',
            'contact_phone',
            'currency',
            'timezone',
            'default_hourly_rate',
            'violation_fine_amount',
            'grace_period_minutes',
            'min_android_version',
            'min_ios_version',
            'app_update_url',
            'force_update',
        ]

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        for field in self.fields.values():
            if isinstance(field.widget, forms.CheckboxInput):
                field.widget.attrs['class'] = 'form-check-input'
            elif isinstance(field.widget, forms.Select):
                field.widget.attrs['class'] = 'form-select'
            else:
                field.widget.attrs['class'] = 'form-control'


class ViolationForm(forms.ModelForm):
    fine_amount = forms.DecimalField(min_value=Decimal('0.01'), max_digits=8, decimal_places=2)
    latitude = forms.DecimalField(min_value=-90, max_value=90, max_digits=9, decimal_places=6)
    longitude = forms.DecimalField(min_value=-180, max_value=180, max_digits=9, decimal_places=6)

    class Meta:
        model = Violation
        fields = [
            'vehicle',
            'zone',
            'violation_type',
            'description',
            'fine_amount',
            'latitude',
            'longitude',
        ]

    def __init__(self, *args, request=None, **kwargs):
        super().__init__(*args, **kwargs)
        vehicles = Vehicle.objects.filter(is_active=True).select_related('user')
        zones = Zone.objects.filter(is_active=True)
        selected_country_id = request.session.get('selected_country_id') if request else None
        if selected_country_id:
            vehicles = vehicles.filter(user__country_id=selected_country_id)
            zones = zones.filter(country_id=selected_country_id)
        self.fields['vehicle'].queryset = vehicles.order_by('license_plate')
        self.fields['zone'].queryset = zones.order_by('name')
        self.fields['description'].required = False
        for field in self.fields.values():
            if isinstance(field.widget, forms.Select):
                field.widget.attrs['class'] = 'form-select'
            else:
                field.widget.attrs['class'] = 'form-control'

    def clean(self):
        cleaned_data = super().clean()
        vehicle = cleaned_data.get('vehicle')
        zone = cleaned_data.get('zone')
        if vehicle and zone and vehicle.user.country_id and zone.country_id:
            if vehicle.user.country_id != zone.country_id:
                self.add_error('zone', _('Select a zone in the vehicle owner’s country.'))
        return cleaned_data


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def get_country_config(request, country_code):
    """
    Get payment and currency configuration for a specific country
    """
    try:
        from apps.common.models import Country
        country = Country.objects.get(iso_code=country_code.upper(), is_active=True)
        
        payment_methods = country.payment_methods or ['wallet']
        exchange_rate = str(country.exchange_rate_to_base)
        
        return Response({
            'country_code': country.iso_code,
            'country_name': country.name,
            'currency_code': country.currency,
            'currency_symbol': country.currency_symbol,
            'payment_methods': payment_methods,
            'exchange_rate': exchange_rate,
        }, status=status.HTTP_200_OK)
        
    except Country.DoesNotExist:
        return Response({
            'error': f'Country with code {country_code} not found'
        }, status=status.HTTP_404_NOT_FOUND)

@login_required
def dashboard_legacy(request):
    """
    Legacy dashboard redirect
    """
    return redirect('dashboard')

@login_required
def placeholder_view(request, feature_name=None):
    """
    Placeholder view for unimplemented features
    """
    context = {
        'page_title': feature_name or 'Feature',
        'feature_name': feature_name or 'This feature',
    }
    return render(request, 'base/placeholder.html', context)

class AdminRequiredMixin(UserPassesTestMixin):
    def test_func(self):
        return self.request.user.is_authenticated and self.request.user.role in [UserRole.ADMIN, UserRole.OFFICER]

class GlobalSearchView(AdminRequiredMixin, TemplateView):
    template_name = 'search/results.html'

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        query = self.request.GET.get('q', '').strip()[:100]
        context['query'] = query
        context['search_performed'] = bool(query)
        if not query:
            return context

        users = User.objects.filter(
            Q(first_name__icontains=query) |
            Q(last_name__icontains=query) |
            Q(phone__icontains=query) |
            Q(email__icontains=query)
        )
        vehicles = Vehicle.objects.select_related('user').filter(
            Q(license_plate__icontains=query) |
            Q(user__first_name__icontains=query) |
            Q(user__last_name__icontains=query) |
            Q(user__phone__icontains=query)
        )
        zones = Zone.objects.filter(
            Q(name__icontains=query) |
            Q(address__icontains=query)
        )
        sessions = ParkingSession.objects.select_related('vehicle__user', 'zone').filter(
            Q(vehicle__license_plate__icontains=query) |
            Q(guest_license_plate__icontains=query) |
            Q(zone__name__icontains=query)
        )
        if self.request.session.get('selected_country_id'):
            country_id = self.request.session['selected_country_id']
            users = users.filter(country_id=country_id)
            vehicles = vehicles.filter(user__country_id=country_id)
            zones = zones.filter(country_id=country_id)
            sessions = sessions.filter(country_id=country_id)

        context.update({
            'users': users.order_by('last_name', 'first_name')[:8],
            'vehicles': vehicles.order_by('license_plate')[:8],
            'zones': zones.order_by('name')[:8],
            'sessions': sessions.order_by('-start_time')[:8],
        })
        return context

class DashboardView(LoginRequiredMixin, TemplateView):
    template_name = 'dashboard/index.html'
    login_url = '/login/'

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)

        config = SystemConfiguration.get_config()
        selected_country_id = self.request.session.get('selected_country_id')
        if selected_country_id:
            try:
                country = Country.objects.get(id=selected_country_id)
                currency_symbol = country.currency_symbol or country.currency
            except Country.DoesNotExist:
                currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        else:
            currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')

        today = timezone.localdate()
        now = timezone.now()
        today_start = timezone.localtime(now).replace(
            hour=0, minute=0, second=0, microsecond=0
        )
        tomorrow_start = today_start + timedelta(days=1)
        month_start = today_start.replace(day=1)
        previous_month_end = month_start - timedelta(microseconds=1)
        previous_month_start = previous_month_end.replace(day=1, hour=0, minute=0, second=0, microsecond=0)

        transactions = Transaction.objects.select_related(
            'user', 'parking_session__zone', 'payment_method'
        )
        sessions = ParkingSession.objects.select_related('vehicle__user', 'zone', 'parking_slot')
        guest_sessions = GuestParkingSession.objects.select_related('zone', 'parking_slot')
        zones = Zone.objects.filter(is_active=True).prefetch_related('slots')
        violations = Violation.objects.select_related('vehicle__user', 'officer', 'zone')
        reservations = Reservation.objects.select_related('vehicle__user', 'zone', 'parking_slot')
        users = User.objects.all()
        if selected_country_id:
            transactions = transactions.filter(country_id=selected_country_id)
            sessions = sessions.filter(country_id=selected_country_id)
            guest_sessions = guest_sessions.filter(country_id=selected_country_id)
            zones = zones.filter(country_id=selected_country_id)
            violations = violations.filter(country_id=selected_country_id)
            reservations = reservations.filter(country_id=selected_country_id)
            users = users.filter(country_id=selected_country_id)

        completed_transactions = transactions.filter(status=TransactionStatus.COMPLETED)
        today_revenue = completed_transactions.filter(
            created_at__gte=today_start, created_at__lt=tomorrow_start
        ).aggregate(total=Sum('amount'))['total'] or 0
        previous_day_revenue = completed_transactions.filter(
            created_at__gte=today_start - timedelta(days=1),
            created_at__lt=today_start,
        ).aggregate(total=Sum('amount'))['total'] or 0
        month_revenue = completed_transactions.filter(
            created_at__gte=month_start, created_at__lt=tomorrow_start
        ).aggregate(total=Sum('amount'))['total'] or 0
        previous_month_revenue = completed_transactions.filter(
            created_at__gte=previous_month_start, created_at__lt=month_start
        ).aggregate(total=Sum('amount'))['total'] or 0

        def percentage_change(current, previous):
            if not previous:
                return None
            return round(((current - previous) / previous) * 100, 1)

        active_sessions = sessions.filter(status=ParkingStatus.ACTIVE)
        active_session_counts = {
            row['zone_id']: row['count']
            for row in active_sessions.values('zone_id').annotate(count=Count('id'))
        }
        zone_occupancy = []
        total_capacity = 0
        occupied_capacity = 0
        for zone in zones:
            capacity = zone.total_slots or len(zone.slots.all())
            occupied = active_session_counts.get(zone.id, 0)
            total_capacity += capacity
            occupied_capacity += min(occupied, capacity)
            if capacity:
                zone_occupancy.append((zone.name, occupied, capacity))
        zone_occupancy.sort(
            key=lambda item: item[1] / item[2] if item[2] else 0,
            reverse=True,
        )
        occupancy_labels = [item[0] for item in zone_occupancy[:5]]
        occupancy_data = [item[1] for item in zone_occupancy[:5]]
        occupancy_stats = [
            (name, round(occupied * 100 / capacity, 1))
            for name, occupied, capacity in zone_occupancy[:5]
        ]
        average_occupancy = (
            occupied_capacity * 100 / total_capacity if total_capacity else 0
        )

        week_start = today_start - timedelta(days=6)
        daily_revenue = {
            item['day']: float(item['total'] or 0)
            for item in completed_transactions.filter(
                created_at__gte=week_start, created_at__lt=tomorrow_start
            ).annotate(day=TruncDate('created_at')).values('day').annotate(
                total=Sum('amount')
            )
        }
        revenue_labels = []
        revenue_data = []
        for offset in range(6, -1, -1):
            date = today - timedelta(days=offset)
            revenue_labels.append(date.strftime('%b %d'))
            revenue_data.append(daily_revenue.get(date, 0))

        violations_today = violations.filter(
            created_at__gte=today_start, created_at__lt=tomorrow_start
        ).count()
        month_violation_total = violations.filter(
            created_at__gte=month_start, created_at__lt=tomorrow_start
        ).count()
        month_violations_paid = violations.filter(
            is_paid=True,
            created_at__gte=month_start,
            created_at__lt=tomorrow_start,
        ).count()
        reservations_this_month = reservations.filter(
            created_at__gte=month_start, created_at__lt=tomorrow_start
        ).count()
        reservations_last_month = reservations.filter(
            created_at__gte=previous_month_start, created_at__lt=month_start
        ).count()
        top_zones = list(
            completed_transactions.filter(
                created_at__gte=month_start,
                parking_session__zone__isnull=False,
            ).values('parking_session__zone__name').annotate(
                revenue=Sum('amount')
            ).order_by('-revenue')[:5]
        )

        context.update({
            'total_users': users.count(),
            'active_users': users.filter(is_active=True).count(),
            'active_staff': users.filter(role__in=[UserRole.ADMIN, UserRole.OFFICER], is_active=True).count(),
            'active_sessions': active_sessions.count(),
            'active_guest_sessions': guest_sessions.filter(status='active').count(),
            'expired_sessions': active_sessions.filter(planned_end_time__lt=now).count(),
            'today_sessions': sessions.filter(created_at__gte=today_start, created_at__lt=tomorrow_start).count(),
            'total_zones': zones.count(),
            'total_slots': total_capacity,
            'total_violations': violations.filter(is_paid=False).count(),
            'violations_today': violations_today,
            'violations_pending': violations.filter(is_paid=False).count(),
            'month_violations': month_violation_total,
            'violation_resolution_pct': round(
                month_violations_paid * 100 / month_violation_total, 1
            ) if month_violation_total else 0,
            'today_revenue': today_revenue,
            'previous_day_revenue': previous_day_revenue,
            'revenue_change': percentage_change(today_revenue, previous_day_revenue),
            'month_revenue': month_revenue,
            'month_revenue_change': percentage_change(month_revenue, previous_month_revenue),
            'month_revenue_percent': min(100, round(
                month_revenue * 100 / max(previous_month_revenue, month_revenue, 1)
            )),
            'month_reservations': reservations_this_month,
            'reservations_change': percentage_change(reservations_this_month, reservations_last_month),
            'reservations_percent': min(100, round(
                reservations_this_month * 100 / max(reservations_last_month, reservations_this_month, 1)
            )),
            'violations_pending': violations.filter(is_paid=False).count(),
            'occupancy_today': round(average_occupancy, 1),
            'average_occupancy': average_occupancy,
            'currency_symbol': currency_symbol,
            'recent_sessions': active_sessions.order_by('-start_time')[:8],
            'recent_violations': violations.order_by('-created_at')[:8],
            'recent_reservations': reservations.filter(
                status__in=['pending_payment', 'confirmed']
            ).order_by('-created_at')[:8],
            'pending_refunds': Refund.objects.filter(
                status=TransactionStatus.PENDING,
                **({'country_id': selected_country_id} if selected_country_id else {}),
            ).count(),
            'top_zones': top_zones,
            'revenue_data': revenue_data,
            'revenue_labels': revenue_labels,
            'occupancy_data': occupancy_data,
            'occupancy_labels': occupancy_labels,
            'occupancy_stats': occupancy_stats,
            'active_zones': zones.count(),
            'zone_count': zones.count(),
            'service_quality_rating': None,
            'service_quality_percent': None,
        })

        return context

class LogoutView(View):
    def post(self, request):
        logout(request)
        return redirect('login')

class SwitchCountryView(AdminRequiredMixin, View):
    """View for superusers to switch their regional context manually."""
    def post(self, request):
        country_id = request.POST.get('country_id')
        next_url = request.POST.get('next', 'dashboard')
        if country_id:
            try:
                country = Country.objects.filter(pk=country_id, is_active=True).first()
            except (ValueError, ValidationError):
                country = None
            if country is None:
                messages.error(request, _("Select an active country from the list."))
                return redirect(next_url)
            request.session['selected_country_id'] = country_id
            request.session.pop('all_countries_scope', None)
            messages.success(request, _("Regional context updated successfully."))
        else:
            request.session.pop('selected_country_id', None)
            request.session['all_countries_scope'] = True
            messages.info(request, _("Showing all countries."))
        
        return redirect(next_url)

class UserListView(AdminRequiredMixin, ListView):
    model = User
    template_name = 'users/list.html'
    context_object_name = 'users'
    paginate_by = 20

    def get_queryset(self):
        active_country = _active_country_id(self.request)
        wallet_queryset = Wallet.all_objects.select_related('country').order_by('country__name')
        if active_country:
            wallet_queryset = wallet_queryset.filter(country_id=active_country)
        queryset = User.objects.select_related('country').prefetch_related(
            Prefetch('wallets', queryset=wallet_queryset, to_attr='dashboard_wallets')
        )
        
        role = self.request.GET.get('role', '').strip()
        if role:
            queryset = queryset.filter(role=role)
            
        if active_country:
            queryset = queryset.filter(country_id=active_country)
            
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(first_name__icontains=search) | 
                Q(last_name__icontains=search) | 
                Q(phone__icontains=search) |
                Q(email__icontains=search)
            )
        return queryset.order_by('-created_at')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        
        selected_country_id = self.request.session.get('selected_country_id')
        if selected_country_id:
            try:
                country = Country.objects.get(id=selected_country_id)
                currency_symbol = country.currency_symbol or country.currency
            except Country.DoesNotExist:
                config = SystemConfiguration.get_config()
                currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        else:
            config = SystemConfiguration.get_config()
            currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
            
        context['currency_symbol'] = currency_symbol
        context['role_choices'] = UserRole.choices
        return context

class UserDetailView(AdminRequiredMixin, DetailView):
    model = User
    template_name = 'users/detail.html'
    context_object_name = 'managed_user'

    def get_queryset(self):
        queryset = User.objects.all()
        active_country = _active_country_id(self.request)
        if active_country and not (
            self.request.user.is_superuser and
            self.kwargs.get(self.pk_url_kwarg) and
            User.objects.filter(
                pk=self.kwargs[self.pk_url_kwarg],
                role=UserRole.ADMIN,
            ).exists()
        ):
            queryset = queryset.filter(country_id=active_country)
        return queryset

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        managed_user = self.object
        country_id = _active_country_id(self.request)

        vehicles = Vehicle.objects.filter(user=managed_user).order_by('-created_at')
        sessions = ParkingSession.objects.select_related(
            'country', 'zone__country', 'parking_slot', 'vehicle'
        ).filter(vehicle__user=managed_user)
        violations = Violation.objects.select_related(
            'country', 'zone__country', 'officer', 'vehicle'
        ).filter(vehicle__user=managed_user)
        transactions = Transaction.objects.select_related(
            'country', 'payment_method', 'parking_session__zone', 'reservation'
        ).filter(user=managed_user)
        wallet_transactions = WalletTransaction.objects.select_related('country').filter(user=managed_user)
        wallets = Wallet.all_objects.select_related('country').filter(user=managed_user)
        if country_id:
            wallets = wallets.filter(country_id=country_id)
        notifications = NotificationEvent.objects.filter(user=managed_user)
        conversations = ChatConversation.objects.filter(user=managed_user)
        if country_id:
            sessions = sessions.filter(country_id=country_id)
            violations = violations.filter(country_id=country_id)
            transactions = transactions.filter(country_id=country_id)
            wallet_transactions = wallet_transactions.filter(country_id=country_id)

        country = (
            Country.objects.filter(pk=country_id).first()
            if country_id else managed_user.country
        )
        config = SystemConfiguration.get_config()
        currency_symbol = (
            (country.currency_symbol or country.currency)
            if country else CURRENCY_SYMBOLS.get(config.currency, '$')
        )
        legacy_wallet_balance = managed_user.wallet_balance_legacy
        if country_id and str(managed_user.country_id) != str(country_id):
            legacy_wallet_balance = Decimal('0.00')
        total_spent_by_currency = [
            {
                'currency': row['country__currency'] or currency_symbol,
                'amount': row['total'],
            }
            for row in transactions.filter(
                status=TransactionStatus.COMPLETED
            ).values('country__currency').annotate(
                total=Sum('amount')
            ).order_by('country__currency')
        ]
        context.update({
            'currency_symbol': currency_symbol,
            'wallet_balance': (
                Wallet.all_objects.filter(
                    user=managed_user, country_id=country_id
                ).values_list('balance', flat=True).first() or Decimal('0.00')
                if country_id else managed_user.wallet_balance_legacy
            ),
            'wallets': wallets.order_by('country__name'),
            'legacy_wallet_balance': legacy_wallet_balance,
            'assigned_zones': managed_user.assigned_zones.order_by('name'),
            'vehicles': vehicles[:10],
            'vehicle_count': vehicles.count(),
            'parking_sessions': sessions.order_by('-start_time')[:10],
            'session_count': sessions.count(),
            'active_session_count': sessions.filter(status=ParkingStatus.ACTIVE).count(),
            'total_spent_by_currency': total_spent_by_currency,
            'transactions': transactions.order_by('-created_at')[:10],
            'transaction_count': transactions.count(),
            'violations': violations.order_by('-created_at')[:10],
            'violation_count': violations.count(),
            'unpaid_violation_count': violations.filter(is_paid=False).count(),
            'wallet_transactions': wallet_transactions.order_by('-created_at')[:10],
            'notifications': notifications.order_by('-created_at')[:8],
            'conversations': conversations.order_by('-created_at')[:8],
            'officer_logs': OfficerLog.objects.filter(
                officer=managed_user
            ).order_by('-created_at')[:10] if managed_user.role == UserRole.OFFICER else [],
        })
        return context

class UserAccountActionView(AdminRequiredMixin, View):
    @transaction.atomic
    def post(self, request, pk):
        managed_user = get_object_or_404(
            User.objects.select_for_update(),
            pk=pk,
        )
        active_country = _active_country_id(request)
        if active_country and str(managed_user.country_id) != str(active_country):
            raise Http404
        if managed_user.pk == request.user.pk and request.POST.get('action') == 'deactivate':
            messages.error(request, _('You cannot deactivate your own account.'))
            return redirect('user-detail', pk=managed_user.pk)
        if (
            not request.user.is_superuser and
            (managed_user.is_superuser or managed_user.is_staff or managed_user.role == UserRole.ADMIN)
        ):
            raise PermissionDenied

        action = request.POST.get('action')
        if action == 'topup':
            if not (request.user.is_staff or request.user.is_superuser):
                raise PermissionDenied
            country = managed_user.country
            if not country and active_country:
                country = Country.objects.filter(pk=active_country).first()
            if not country:
                country = request.user.country
            amount = Decimal('10000.00')
            managed_user.adjust_wallet_balance(
                amount,
                country=country,
                transaction_type='topup',
                description=_('Admin wallet top-up by %(phone)s') % {
                    'phone': request.user.phone,
                },
            )
            OfficerLog.objects.create(
                officer=request.user,
                action='user_wallet_topup',
                details={
                    'user_id': str(managed_user.pk),
                    'amount': str(amount),
                    'currency': country.currency if country else DEFAULT_CURRENCY,
                },
            )
            messages.success(
                request,
                _('Wallet topped up by %(amount)s %(currency)s.') % {
                    'amount': amount,
                    'currency': country.currency if country else DEFAULT_CURRENCY,
                },
            )
            return redirect('user-detail', pk=managed_user.pk)

        updates = {
            'activate': ('is_active', True, _('User account activated.')),
            'deactivate': ('is_active', False, _('User account deactivated.')),
            'verify': ('is_verified', True, _('User account marked as verified.')),
            'unverify': ('is_verified', False, _('User account verification removed.')),
        }
        update = updates.get(action)
        if not update:
            messages.error(request, _('Unsupported user account action.'))
            return redirect('user-detail', pk=managed_user.pk)

        field, value, message = update
        old_value = getattr(managed_user, field)
        setattr(managed_user, field, value)
        managed_user.save(update_fields=[field, 'updated_at'])
        OfficerLog.objects.create(
            officer=request.user,
            action=f'user_{action}',
            details={
                'user_id': str(managed_user.pk),
                'field': field,
                'old_value': old_value,
                'new_value': value,
            },
        )
        messages.success(request, message)
        return redirect('user-detail', pk=managed_user.pk)

class UserCreateView(AdminRequiredMixin, CreateView):
    model = User
    template_name = 'users/form.html'
    form_class = UserAdminCreateForm

    def get_form_kwargs(self):
        kwargs = super().get_form_kwargs()
        kwargs['requester'] = self.request.user
        kwargs['country_id'] = _active_country_id(self.request)
        return kwargs

    def get_initial(self):
        initial = super().get_initial()
        country_id = _active_country_id(self.request) or self.request.user.country_id
        if country_id:
            initial['country'] = country_id
        return initial

    def form_valid(self, form):
        if not form.cleaned_data.get('country'):
            country_id = _active_country_id(self.request)
            country = (
                Country.objects.filter(pk=country_id, is_active=True).first()
                if country_id else None
            )
            form.instance.country = country or self.request.user.country

        if not form.admin_invitation:
            return super().form_valid(form)
        try:
            with transaction.atomic():
                self.object = form.save()
                send_admin_account_invitation(self.object, self.request)
        except EmailDeliveryError as exc:
            logging.getLogger(__name__).warning(
                'Admin account invitation delivery failed: %s',
                exc,
            )
            self.object = None
            form.add_error(
                None,
                _('The admin invitation could not be sent. The account was not created; please try again.'),
            )
            return self.form_invalid(form)

        messages.success(self.request, _('Admin account created and invitation email sent.'))
        return redirect(self.get_success_url())

    def get_success_url(self):
        return reverse_lazy('user-detail', kwargs={'pk': self.object.pk})

class UserUpdateView(AdminRequiredMixin, UpdateView):
    model = User
    template_name = 'users/form.html'
    form_class = UserAdminChangeForm

    def get_queryset(self):
        queryset = super().get_queryset()
        if not self.request.user.is_superuser:
            queryset = queryset.exclude(
                Q(is_superuser=True) | Q(is_staff=True) | Q(role=UserRole.ADMIN)
            )
        selected_country_id = self.request.session.get('selected_country_id')
        if selected_country_id:
            queryset = queryset.filter(country_id=selected_country_id)
        return queryset

    def get_form_kwargs(self):
        kwargs = super().get_form_kwargs()
        kwargs['requester'] = self.request.user
        kwargs['country_id'] = self.request.session.get('selected_country_id')
        return kwargs

    def get_success_url(self):
        return reverse_lazy('user-detail', kwargs={'pk': self.object.pk})

class VehicleListView(AdminRequiredMixin, ListView):
    model = Vehicle
    template_name = 'vehicles/list.html'
    context_object_name = 'vehicles'
    paginate_by = 20

    def get_queryset(self):
        queryset = Vehicle.objects.select_related('user').prefetch_related(
            'parking_sessions', 'violations'
        ).all()
        search = self.request.GET.get('search')
        if search:
            queryset = queryset.filter(
                Q(license_plate__icontains=search) |
                Q(user__first_name__icontains=search) |
                Q(user__last_name__icontains=search) |
                Q(make__icontains=search) |
                Q(model__icontains=search)
            )
        return queryset.order_by('-created_at')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        context['users'] = User.objects.filter(role='driver', is_active=True).order_by('first_name')
        return context

class VehicleDetailView(AdminRequiredMixin, TemplateView):
    template_name = 'vehicles/detail.html'
    
    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        vehicle = get_object_or_404(Vehicle, pk=kwargs['pk'])
        
        parking_sessions = ParkingSession.objects.filter(
            vehicle=vehicle
        ).select_related('zone', 'parking_slot').order_by('-created_at')
        
        violations = Violation.objects.filter(
            vehicle=vehicle
        ).select_related('officer', 'zone').order_by('-created_at')
        
        transactions = Transaction.objects.filter(
            parking_session__vehicle=vehicle
        ).select_related('parking_session', 'payment_method').order_by('-created_at')
        
        total_sessions = parking_sessions.count()
        active_sessions = parking_sessions.filter(status=ParkingStatus.ACTIVE).count()
        completed_sessions = parking_sessions.filter(status=ParkingStatus.COMPLETED).count()
        total_violations = violations.count()
        unpaid_violations = violations.filter(is_paid=False).count()
        total_spent = transactions.filter(
            status='completed'
        ).aggregate(total=Sum('amount'))['total'] or 0
        
        current_session = parking_sessions.filter(status=ParkingStatus.ACTIVE).first()
        
        config = SystemConfiguration.get_config()
        currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        
        context.update({
            'vehicle': vehicle,
            'parking_sessions': parking_sessions[:10],  
            'violations': violations[:10],  
            'transactions': transactions[:10],  
            'total_sessions': total_sessions,
            'active_sessions': active_sessions,
            'completed_sessions': completed_sessions,
            'total_violations': total_violations,
            'unpaid_violations': unpaid_violations,
            'total_spent': total_spent,
            'current_session': current_session,
            'currency_symbol': currency_symbol,
        })
        
        return context

class ZoneListView(AdminRequiredMixin, ListView):
    model = Zone
    template_name = 'zones/list.html'
    context_object_name = 'zones'
    paginate_by = 20
    
    def get_queryset(self):
        return Zone.objects.select_related().prefetch_related('slots').all().order_by('-created_at')
    
    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        zones = context['zones']
        config = SystemConfiguration.get_config()
        default_currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        for zone in zones:
            zone.total_capacity = zone.total_slots if zone.total_slots > 0 else 50
            zone.calculated_occupancy_rate = (zone.active_sessions_count * 100) // zone.total_capacity if zone.total_capacity > 0 else 0
            zone.currency_symbol = (
                zone.country.currency_symbol or zone.country.currency
                if zone.country else default_currency_symbol
            )
        
        return context


def _zone_map_entry(zone, occupied_slots, total_slots, default_currency_symbol):
    return {
        'id': str(zone.pk),
        'name': zone.name,
        'latitude': float(zone.latitude) if zone.latitude is not None else None,
        'longitude': float(zone.longitude) if zone.longitude is not None else None,
        'totalSlots': total_slots,
        'occupiedSlots': occupied_slots,
        'isActive': zone.is_active,
        'hourlyRate': float(zone.hourly_rate),
        'currencySymbol': (
            zone.country.currency_symbol or zone.country.currency
            if zone.country else default_currency_symbol
        ),
        'detailUrl': reverse('zone-detail', args=[zone.pk]),
    }


class ZoneDetailView(AdminRequiredMixin, DetailView):
    model = Zone
    template_name = 'zones/detail.html'
    context_object_name = 'zone'

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        zone = self.object
        active_sessions = ParkingSession.objects.filter(
            zone=zone,
            status=ParkingStatus.ACTIVE
        ).select_related('vehicle', 'parking_slot').order_by('-start_time')

        recent_sessions = ParkingSession.objects.filter(
            zone=zone,
            status=ParkingStatus.COMPLETED
        ).select_related('vehicle', 'parking_slot').order_by('-actual_end_time')[:10]

        recent_violations = Violation.objects.filter(
            zone=zone
        ).select_related('vehicle', 'officer').order_by('-created_at')[:10]

        total_slots = zone.slots.count() or zone.total_slots or 50
        occupied_slots = active_sessions.count()
        available_slots = max(0, total_slots - occupied_slots)
        occupancy_rate = (occupied_slots / total_slots * 100) if total_slots > 0 else 0

        today = timezone.localdate()
        today_revenue = Transaction.objects.filter(
            parking_session__zone=zone,
            created_at__date=today,
            status='completed'
        ).aggregate(total=Sum('amount'))['total'] or 0

        config = SystemConfiguration.get_config()
        currency_symbol = (
            zone.country.currency_symbol or zone.country.currency
            if zone.country else CURRENCY_SYMBOLS.get(config.currency, '$')
        )
        
        context.update({
            'active_sessions': active_sessions,
            'recent_sessions': recent_sessions,
            'recent_violations': recent_violations,
            'total_slots_count': total_slots,
            'occupied_count': occupied_slots,
            'available_count': available_slots,
            'occupancy_rate': occupancy_rate,
            'today_revenue': today_revenue,
            'currency_symbol': currency_symbol,
            'google_maps_api_key': settings.GOOGLE_MAPS_API_KEY,
            'zone_map_config': {
                'apiKey': settings.GOOGLE_MAPS_API_KEY,
                'language': self.request.LANGUAGE_CODE,
                'selectedZoneId': str(zone.pk),
                'zones': [_zone_map_entry(zone, occupied_slots, total_slots, currency_symbol)],
                'messages': {
                    'apiKeyMissing': _('The Google Maps API key is not configured.'),
                    'loadFailed': _('The zone map could not be loaded. Try again later.'),
                    'noCoordinates': _('This zone has no location coordinates.'),
                    'occupancy': _('Occupancy'),
                    'rate': _('Hourly rate'),
                    'viewDetails': _('View zone details'),
                },
            },
        })
        
        return context

class ZoneCreateView(AdminRequiredMixin, CreateView):
    model = Zone
    template_name = 'zones/form.html'
    fields = ['name', 'description', 'hourly_rate', 'max_duration_hours', 'total_slots', 'latitude', 'longitude', 
             'radius_meters', 'zone_image', 'diagram_image', 'diagram_width', 'diagram_height', 'is_active']
    success_url = reverse_lazy('zone-list')
    
    def form_valid(self, form):
        response = super().form_valid(form)
        zone = self.object
        total_slots = zone.total_slots
        
        if total_slots > 0:
            slots_per_row = 10
            slot_width = 50
            slot_height = 50
            
            for i in range(total_slots):
                row = i // slots_per_row
                col = i % slots_per_row
                
                ParkingSlot.objects.create(
                    zone=zone,
                    slot_code=f"S{i+1:03d}",
                    diagram_x=col * slot_width,
                    diagram_y=row * slot_height,
                    diagram_width=40,
                    diagram_height=40,
                    slot_type='regular',
                    status='available'
                )
        
        messages.success(self.request, _('Zone "%(name)s" created with %(count)d parking slots!') % {'name': zone.name, 'count': total_slots})
        return response

class ZoneMapView(AdminRequiredMixin, TemplateView):
    template_name = 'zones/map.html'
    
    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        zones = Zone.objects.select_related('country').filter(is_active=True)
        config = SystemConfiguration.get_config()
        default_currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        zones_data = []
        for zone in zones:
            active_sessions = ParkingSession.objects.filter(zone=zone, status=ParkingStatus.ACTIVE)
            total_slots = zone.slots.count() or 50
            occupied_slots = active_sessions.count()
            zones_data.append(_zone_map_entry(zone, occupied_slots, total_slots, default_currency_symbol))
        
        import json
        context['zones_data'] = json.dumps(zones_data)
        context['google_maps_api_key'] = settings.GOOGLE_MAPS_API_KEY
        context['selected_zone_id'] = self.request.GET.get('zone', '')
        context['zone_map_config'] = {
            'apiKey': settings.GOOGLE_MAPS_API_KEY,
            'language': self.request.LANGUAGE_CODE,
            'selectedZoneId': context['selected_zone_id'],
            'zones': zones_data,
            'messages': {
                'apiKeyMissing': _('The Google Maps API key is not configured.'),
                'loadFailed': _('The zone map could not be loaded. Try again later.'),
                'noCoordinates': _('No zones with map coordinates are available.'),
                'occupancy': _('Occupancy'),
                'rate': _('Hourly rate'),
                'viewDetails': _('View zone details'),
            },
        }
        return context

class ZoneUpdateView(AdminRequiredMixin, UpdateView):
    model = Zone
    template_name = 'zones/form.html'
    fields = ['name', 'description', 'hourly_rate', 'max_duration_hours', 'total_slots', 'latitude', 'longitude', 
             'radius_meters', 'zone_image', 'diagram_image', 'diagram_width', 'diagram_height', 'is_active']
    success_url = reverse_lazy('zone-list')
    
    def form_valid(self, form):
        old_total = self.object.slots.count()
        new_total = form.cleaned_data['total_slots']
        
        response = super().form_valid(form)
        zone = self.object
        if new_total > old_total:
            slots_per_row = 10
            slot_width = 50
            slot_height = 50
            
            for i in range(old_total, new_total):
                row = i // slots_per_row
                col = i % slots_per_row
                
                ParkingSlot.objects.create(
                    zone=zone,
                    slot_code=f"S{i+1:03d}",
                    diagram_x=col * slot_width,
                    diagram_y=row * slot_height,
                    diagram_width=40,
                    diagram_height=40,
                    slot_type='regular',
                    status='available'
                )
            messages.success(self.request, _('Added %(count)d new parking slots!') % {'count': new_total - old_total})
        elif new_total < old_total:
            excess_slots = zone.slots.filter(status='available').order_by('-created_at')[:old_total - new_total]
            deleted_count = excess_slots.count()
            excess_slots.delete()
            messages.warning(self.request, _('Removed %(count)d available parking slots.') % {'count': deleted_count})
        
        return response

class ZoneDiagramView(AdminRequiredMixin, TemplateView):
    template_name = 'zones/diagram.html'

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        zone = get_object_or_404(Zone, pk=kwargs['pk'])
        slots = zone.slots.all()
        active_sessions = ParkingSession.objects.filter(
            zone=zone,
            status=ParkingStatus.ACTIVE
        ).select_related('vehicle', 'parking_slot')
        occupied_slots = {session.parking_slot_id: session for session in active_sessions if session.parking_slot_id}
        for slot in slots:
            if slot.id in occupied_slots:
                slot.current_status = 'occupied'
                slot.current_vehicle = occupied_slots[slot.id].vehicle.license_plate
            else:
                slot.current_status = 'available'
                slot.current_vehicle = None
        try:
            boundaries = zone.boundaries.all()
        except:
            boundaries = []
        
        try:
            entrances = zone.entrances.all()
        except:
            entrances = []
        
        try:
            drive_paths = zone.drive_paths.all()
        except:
            drive_paths = []
        
        context.update({
            'zone': zone,
            'slots': slots,
            'boundaries': boundaries,
            'entrances': entrances,
            'drive_paths': drive_paths,
            'active_sessions': active_sessions,
            'occupied_count': len(occupied_slots),
            'available_count': slots.count() - len(occupied_slots)
        })
        return context
class SessionListView(AdminRequiredMixin, ListView):
    model = ParkingSession
    template_name = 'sessions/list.html'
    context_object_name = 'sessions'
    paginate_by = 20

    def get_queryset(self):
        queryset = ParkingSession.objects.select_related(
            'country', 'vehicle__user', 'zone__country', 'parking_slot'
        )
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(vehicle__license_plate__icontains=search) |
                Q(guest_license_plate__icontains=search) |
                Q(zone__name__icontains=search) |
                Q(vehicle__user__phone__icontains=search)
            )
        status_filter = self.request.GET.get('status')
        if status_filter in ParkingStatus.values:
            queryset = queryset.filter(status=status_filter)
        elif status_filter:
            messages.error(self.request, _('Invalid session status filter.'))
            queryset = queryset.none()
        return queryset.order_by('-start_time')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        context['currency_symbol'] = CURRENCY_SYMBOLS.get(config.currency, '$')
        active_country_id = _active_country_id(self.request)
        sessions = ParkingSession.objects.all()
        transactions = Transaction.objects.filter(status=TransactionStatus.COMPLETED)
        if active_country_id:
            sessions = sessions.filter(country_id=active_country_id)
            transactions = transactions.filter(country_id=active_country_id)
        today = timezone.localdate()
        today_transactions = transactions.filter(created_at__date=today)
        if active_country_id:
            country = Country.objects.filter(pk=active_country_id).first()
            revenue_today_by_currency = [{
                'currency': country.currency if country else config.currency,
                'amount': today_transactions.aggregate(total=Sum('amount'))['total'] or Decimal('0.00'),
            }]
        else:
            revenue_today_by_currency = [
                {
                    'currency': row['country__currency'] or config.currency,
                    'amount': row['total'],
                }
                for row in today_transactions.values('country__currency').annotate(
                    total=Sum('amount')
                ).order_by('country__currency')
            ]
        context.update({
            'active_count': sessions.filter(status=ParkingStatus.ACTIVE).count(),
            'today_count': sessions.filter(created_at__date=today).count(),
            'expired_count': sessions.filter(
                status=ParkingStatus.ACTIVE,
                planned_end_time__lt=timezone.now(),
            ).count(),
            'today_revenue_by_currency': revenue_today_by_currency,
            'now': timezone.now(),
        })
        return context


class SessionDetailView(AdminRequiredMixin, DetailView):
    model = ParkingSession
    template_name = 'sessions/detail.html'
    context_object_name = 'session'

    def get_queryset(self):
        return ParkingSession.objects.select_related(
            'vehicle__user', 'zone', 'parking_slot'
        ).prefetch_related('transactions__payment_method', 'violations')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        context['currency_symbol'] = CURRENCY_SYMBOLS.get(config.currency, '$')
        context['now'] = timezone.now()
        return context

class PaymentListView(AdminRequiredMixin, ListView):
    model = Transaction
    template_name = 'payments/list.html'
    context_object_name = 'transactions'
    paginate_by = 20

    def get_queryset(self):
        queryset = Transaction.objects.select_related(
            'country', 'user', 'parking_session__zone__country',
            'reservation__zone__country', 'payment_method'
        ).order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            search_filter = (
                Q(user__first_name__icontains=search) |
                Q(user__last_name__icontains=search) |
                Q(user__phone__icontains=search) |
                Q(user__email__icontains=search) |
                Q(reservation__payment_reference__icontains=search)
            )
            try:
                search_filter |= Q(id=UUID(search))
            except ValueError:
                pass
            queryset = queryset.filter(search_filter)
        
        status_filter = self.request.GET.get('status')
        if status_filter in TransactionStatus.values:
            queryset = queryset.filter(status=status_filter)
        elif status_filter:
            messages.error(self.request, _('Invalid transaction status filter.'))
            queryset = queryset.none()

        date_from = self.request.GET.get('date_from')
        date_to = self.request.GET.get('date_to')
        parsed_from = parse_date(date_from) if date_from else None
        parsed_to = parse_date(date_to) if date_to else None
        if (date_from and not parsed_from) or (date_to and not parsed_to):
            messages.error(self.request, _('Enter valid dates for the transaction date range.'))
            return queryset.none()
        if parsed_from and parsed_to and parsed_from > parsed_to:
            messages.error(self.request, _('The start date must be on or before the end date.'))
            return queryset.none()
        if parsed_from:
            queryset = queryset.filter(created_at__date__gte=parsed_from)
        if parsed_to:
            queryset = queryset.filter(created_at__date__lte=parsed_to)
            
        return queryset

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        
        selected_country_id = self.request.session.get('selected_country_id')
        if selected_country_id:
            try:
                country = Country.objects.get(id=selected_country_id)
                currency_symbol = country.currency_symbol or country.currency
            except Country.DoesNotExist:
                currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        else:
            currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        
        today = timezone.localdate()
        transactions = Transaction.objects.all()
        refunds = Refund.objects.filter(status=TransactionStatus.PENDING)
        if selected_country_id:
            transactions = transactions.filter(country_id=selected_country_id)
            refunds = refunds.filter(country_id=selected_country_id)
        today_revenue = transactions.filter(
            created_at__date=today,
            status=TransactionStatus.COMPLETED
        ).aggregate(total=Sum('amount'))['total'] or 0
        
        today_transactions = transactions.filter(created_at__date=today).count()
        
        pending_refunds = refunds.aggregate(total=Sum('amount'))['total'] or 0
        
        success_rate = transactions.filter(
            created_at__date=today
        ).aggregate(
            total=Count('id'),
            successful=Count('id', filter=Q(status='completed'))
        )
        
        if success_rate['total'] > 0:
            success_percentage = (success_rate['successful'] / success_rate['total']) * 100
        else:
            success_percentage = 0
        
        context.update({
            'currency_symbol': currency_symbol,
            'today_revenue': today_revenue,
            'today_transactions': today_transactions,
            'pending_refunds': pending_refunds,
            'success_rate': success_percentage,
        })
        return context


class TransactionExportView(AdminRequiredMixin, View):
    def get(self, request):
        view = PaymentListView()
        view.setup(request)
        transactions = view.get_queryset().select_related(
            'user', 'payment_method', 'parking_session', 'reservation'
        )
        response = HttpResponse(content_type='text/csv')
        response['Content-Disposition'] = 'attachment; filename="parking-transactions.csv"'
        writer = csv.writer(response)
        writer.writerow([
            'Transaction ID',
            'Created at',
            'User',
            'Phone',
            'Amount',
            'Currency',
            'Status',
            'Payment gateway',
            'Parking session ID',
            'Reservation ID',
        ])
        for transaction_record in transactions.iterator(chunk_size=500):
            country = transaction_record.country
            currency = country.currency if country else ''
            writer.writerow([
                transaction_record.pk,
                transaction_record.created_at.isoformat(),
                transaction_record.user.full_name,
                transaction_record.user.phone,
                transaction_record.amount,
                currency,
                transaction_record.status,
                transaction_record.payment_method.gateway if transaction_record.payment_method else '',
                transaction_record.parking_session_id or '',
                transaction_record.reservation_id or '',
            ])
        return response


class WalletTransactionExportView(AdminRequiredMixin, View):
    def get(self, request):
        view = WalletTransactionListView()
        view.setup(request)
        wallet_transactions = view.get_queryset()
        response = HttpResponse(content_type='text/csv')
        response['Content-Disposition'] = 'attachment; filename="parking-wallet-ledger.csv"'
        writer = csv.writer(response)
        writer.writerow([
            'Transaction ID', 'Created at', 'User', 'Phone', 'Type',
            'Amount', 'Currency', 'Opening balance', 'Closing balance',
            'Status', 'Description',
        ])
        for record in wallet_transactions.iterator(chunk_size=500):
            writer.writerow([
                record.pk,
                record.created_at.isoformat(),
                record.user.full_name,
                record.user.phone,
                record.transaction_type,
                record.amount,
                record.country.currency if record.country else '',
                record.opening_balance,
                record.closing_balance,
                record.status,
                record.description,
            ])
        return response


class TransactionDetailView(AdminRequiredMixin, DetailView):
    model = Transaction
    template_name = 'payments/detail.html'
    context_object_name = 'transaction'

    def get_queryset(self):
        return Transaction.objects.select_related(
            'user', 'payment_method', 'parking_session__zone',
            'parking_session__vehicle', 'reservation__zone', 'reservation__vehicle',
        ).prefetch_related('refunds')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        context['invoice'] = Invoice.objects.filter(transaction=self.object).first()
        context['currency_symbol'] = (
            self.object.country.currency_symbol or self.object.country.currency
            if self.object.country else CURRENCY_SYMBOLS.get(
                SystemConfiguration.get_config().currency, '$'
            )
        )
        return context


class AdminInvoiceDownloadView(AdminRequiredMixin, View):
    def get(self, request, transaction_id):
        invoice = get_object_or_404(
            Invoice.objects.select_related(
                'transaction__user',
                'transaction__parking_session__zone',
                'transaction__parking_session__vehicle',
                'transaction__reservation__zone',
                'transaction__reservation__vehicle',
                'transaction__country',
            ),
            transaction_id=transaction_id,
            transaction__status=TransactionStatus.COMPLETED,
        )
        if invoice.pdf_file:
            response = HttpResponse(invoice.pdf_file.read(), content_type='application/pdf')
            response['Content-Disposition'] = (
                f'attachment; filename="{invoice.invoice_number}.pdf"'
            )
            return response

        transaction_record = invoice.transaction
        session = transaction_record.parking_session
        reservation = transaction_record.reservation
        zone = session.zone if session else reservation.zone if reservation else None
        vehicle = session.vehicle if session else reservation.vehicle if reservation else None
        country = zone.country if zone and zone.country_id else transaction_record.country
        invoice_html = render_to_string('payments/invoice_download.html', {
            'invoice': invoice,
            'transaction': transaction_record,
            'zone_name': zone.name if zone else _('Parking'),
            'vehicle_plate': vehicle.license_plate if vehicle else '—',
            'currency_symbol': (
                country.currency_symbol if country else
                CURRENCY_SYMBOLS.get(SystemConfiguration.get_config().currency, '$')
            ),
            'session': session,
            'reservation': reservation,
        }, request=request)
        response = HttpResponse(invoice_html, content_type='text/html; charset=utf-8')
        response['Content-Disposition'] = (
            f'attachment; filename="{invoice.invoice_number}.html"'
        )
        return response


class RefundRequestView(AdminRequiredMixin, View):
    @transaction.atomic
    def post(self, request):
        transaction_id = request.POST.get('transaction_id', '').strip()
        reason = request.POST.get('reason', '').strip()
        notes = request.POST.get('notes', '').strip()
        try:
            amount = Decimal(request.POST.get('amount', '').strip())
        except (InvalidOperation, ValueError):
            messages.error(request, _('Enter a valid refund amount.'))
            return redirect('payment-list')

        if amount <= 0 or not amount.is_finite():
            messages.error(request, _('Refund amount must be greater than zero.'))
            return redirect('payment-list')
        if not reason or len(reason) > 200 or len(notes) > 120:
            messages.error(request, _('Select a reason and keep notes to 120 characters or fewer.'))
            return redirect('payment-list')
        try:
            transaction_uuid = UUID(transaction_id)
        except ValueError:
            messages.error(request, _('Select a valid transaction.'))
            return redirect('payment-list')

        transaction_record = get_object_or_404(
            Transaction.objects.select_for_update(),
            pk=transaction_uuid,
        )
        if transaction_record.status != TransactionStatus.COMPLETED:
            messages.error(request, _('Only completed transactions can be refunded.'))
            return redirect('payment-list')

        already_requested = Refund.objects.filter(
            original_transaction=transaction_record,
            status__in=[TransactionStatus.PENDING, TransactionStatus.COMPLETED],
        ).aggregate(total=Sum('amount'))['total'] or Decimal('0')
        refundable_amount = transaction_record.amount - already_requested
        if amount > refundable_amount:
            messages.error(
                request,
                _('Refund exceeds the remaining refundable amount of %(amount)s.') % {
                    'amount': refundable_amount,
                },
            )
            return redirect('payment-list')

        reason_text = f'{reason}: {notes}' if notes else reason
        refund = Refund.objects.create(
            original_transaction=transaction_record,
            amount=amount.quantize(Decimal('0.01')),
            reason=reason_text[:200],
            status=TransactionStatus.PENDING,
            country=transaction_record.country,
        )
        OfficerLog.objects.create(
            officer=request.user,
            action='refund_requested',
            details={
                'refund_id': str(refund.pk),
                'transaction_id': str(transaction_record.pk),
                'amount': str(refund.amount),
            },
        )
        messages.success(
            request,
            _('Refund request recorded as pending. No funds were transferred; settle it with the payment provider before marking it complete.'),
        )
        return redirect('refund-list')


class ViolationCreateView(AdminRequiredMixin, CreateView):
    model = Violation
    form_class = ViolationForm
    template_name = 'violations/form.html'

    def get_form_kwargs(self):
        kwargs = super().get_form_kwargs()
        kwargs['request'] = self.request
        return kwargs

    @transaction.atomic
    def form_valid(self, form):
        violation = form.save(commit=False)
        violation.officer = self.request.user
        violation.country = violation.zone.country
        violation.is_paid = False
        violation.save()
        self.object = violation

        for evidence_file in self.request.FILES.getlist('evidence'):
            ViolationEvidence.objects.create(
                violation=violation,
                image=evidence_file,
            )
        OfficerLog.objects.create(
            officer=self.request.user,
            action='violation_issued',
            details={
                'violation_id': str(violation.pk),
                'vehicle_id': str(violation.vehicle_id),
                'zone_id': str(violation.zone_id),
                'fine_amount': str(violation.fine_amount),
            },
        )
        try:
            from apps.notifications.notification_triggers import notify_violation_issued
            notify_violation_issued(violation)
        except Exception:
            logging.getLogger(__name__).exception(
                'Violation %s was saved but its notification could not be sent.',
                violation.pk,
            )
            messages.warning(
                self.request,
                _('The violation was recorded, but its notification could not be sent.'),
            )
        messages.success(self.request, _('Violation recorded and left unpaid for collection.'))
        return redirect('violation-detail', pk=violation.pk)


class ViolationDetailView(AdminRequiredMixin, DetailView):
    model = Violation
    template_name = 'violations/detail.html'
    context_object_name = 'violation'

    def get_queryset(self):
        return Violation.objects.select_related(
            'vehicle__user', 'zone', 'officer', 'parking_session'
        ).prefetch_related('evidence')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        selected_country_id = self.request.session.get('selected_country_id')
        if selected_country_id:
            country = Country.objects.filter(pk=selected_country_id).first()
        else:
            country = None
        context['currency_symbol'] = (
            (country.currency_symbol or country.currency)
            if country else CURRENCY_SYMBOLS.get(config.currency, '$')
        )
        return context


class ViolationMarkPaidView(AdminRequiredMixin, View):
    @transaction.atomic
    def post(self, request, pk):
        violation = get_object_or_404(
            Violation.objects.select_for_update().select_related('vehicle__user'),
            pk=pk,
        )
        if violation.is_paid:
            messages.info(request, _('This violation has already been paid.'))
            return redirect('violation-detail', pk=violation.pk)

        user = User.objects.select_for_update().get(pk=violation.vehicle.user_id)
        country = violation.country or user.country
        if country:
            wallet, _wallet_created = Wallet.objects.select_for_update().get_or_create(
                user=user,
                country=country,
            )
            balance = wallet.balance
        else:
            balance = user.wallet_balance_legacy
        if balance < violation.fine_amount:
            messages.error(
                request,
                _('The user’s wallet balance is insufficient to collect this fine.'),
            )
            return redirect('violation-detail', pk=violation.pk)

        user.adjust_wallet_balance(
            -violation.fine_amount,
            country=country,
            transaction_type='fine_payment',
            description=_('Wallet payment for violation %(id)s') % {'id': violation.pk},
            parking_session=violation.parking_session,
        )
        violation.is_paid = True
        violation.paid_at = timezone.now()
        violation.save(update_fields=['is_paid', 'paid_at'])
        OfficerLog.objects.create(
            officer=request.user,
            action='violation_paid_from_wallet',
            details={
                'violation_id': str(violation.pk),
                'amount': str(violation.fine_amount),
                'user_id': str(user.pk),
            },
        )
        messages.success(request, _('Fine collected from the user’s wallet.'))
        return redirect('violation-detail', pk=violation.pk)

class ViolationListView(AdminRequiredMixin, ListView):
    model = Violation
    template_name = 'violations/list.html'
    context_object_name = 'violations'
    paginate_by = 20

    def get_queryset(self):
        queryset = Violation.objects.select_related(
            'vehicle__user', 'officer', 'zone'
        ).prefetch_related('evidence').order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(vehicle__license_plate__icontains=search) |
                Q(vehicle__user__phone__icontains=search) |
                Q(vehicle__user__first_name__icontains=search) |
                Q(vehicle__user__last_name__icontains=search) |
                Q(zone__name__icontains=search)
            )
        status_filter = self.request.GET.get('status')
        if status_filter == 'paid':
            queryset = queryset.filter(is_paid=True)
        elif status_filter == 'unpaid':
            queryset = queryset.filter(is_paid=False)
        elif status_filter:
            messages.error(self.request, _('Invalid violation payment status filter.'))
            queryset = queryset.none()
        return queryset

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        
        selected_country_id = self.request.session.get('selected_country_id')
        if selected_country_id:
            try:
                country = Country.objects.get(id=selected_country_id)
                currency_symbol = country.currency_symbol or country.currency
            except Country.DoesNotExist:
                currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        else:
            currency_symbol = CURRENCY_SYMBOLS.get(config.currency, '$')
        
        today = timezone.localdate()
        month_start = today.replace(day=1)
        selected_country_id = self.request.session.get('selected_country_id')
        all_violations = Violation.objects.all()
        if selected_country_id:
            all_violations = all_violations.filter(country_id=selected_country_id)
        unpaid_violations = all_violations.filter(is_paid=False).count()
        paid_today = all_violations.filter(
            is_paid=True, paid_at__date=today
        ).count()
        this_month = all_violations.filter(
            created_at__date__gte=month_start,
            created_at__date__lte=today,
        ).count()
        total_revenue = all_violations.filter(
            is_paid=True
        ).aggregate(total=Sum('fine_amount'))['total'] or 0
        
        context.update({
            'currency_symbol': currency_symbol,
            'unpaid_violations': unpaid_violations,
            'paid_today': paid_today,
            'this_month': this_month,
            'total_revenue': total_revenue,
            'filtered_violation_count': self.get_queryset().count(),
        })
        return context

class CheckPlateAjaxView(AdminRequiredMixin, View):
    def get(self, request):
        plate = request.GET.get('plate', '').strip()
        if not plate:
            return JsonResponse({'error': _('Plate number required')}, status=400)
        
        try:
            vehicle = Vehicle.objects.get(license_plate__iexact=plate, is_active=True)
            active_session = ParkingSession.objects.filter(
                vehicle=vehicle, status=ParkingStatus.ACTIVE
            ).select_related('zone').first()
            
            data = {
                'vehicle_id': str(vehicle.pk),
                'vehicle': {
                    'license_plate': vehicle.license_plate,
                    'owner': vehicle.user.full_name,
                    'make': vehicle.make,
                    'model': vehicle.model,
                    'color': vehicle.color
                },
                'active_session': None,
                'violations_count': vehicle.violations.filter(is_paid=False).count()
            }
            
            if active_session:
                is_expired = timezone.now() > active_session.planned_end_time
                local_start = get_user_local_time(vehicle.user, active_session.start_time)
                local_end = get_user_local_time(vehicle.user, active_session.planned_end_time)
                
                data['active_session'] = {
                    'zone': active_session.zone.name,
                    'start_time': local_start.strftime('%Y-%m-%d %H:%M'),
                    'planned_end': local_end.strftime('%Y-%m-%d %H:%M'),
                    'is_expired': is_expired,
                    'duration_minutes': active_session.duration_minutes
                }
            
            return JsonResponse(data)
            
        except Vehicle.DoesNotExist:
            return JsonResponse({'error': _('Vehicle not found')}, status=404)

class TerminateSessionAjaxView(AdminRequiredMixin, View):
    """
    Admin-only AJAX view to terminate any parking session
    """
    @transaction.atomic
    def post(self, request, session_id):
        session = get_object_or_404(
            ParkingSession.objects.select_for_update().select_related('vehicle'),
            pk=session_id,
        )
        if session.status != ParkingStatus.ACTIVE:
            if session.status == ParkingStatus.COMPLETED:
                return JsonResponse({
                    'success': True,
                    'already_ended': True,
                    'message': _('Session has already ended.'),
                })
            return JsonResponse({'error': _('Session is not active.')}, status=400)
        if not session.vehicle:
            return JsonResponse({
                'error': _('Guest sessions must be ended from Guest Sessions management.'),
            }, status=400)

        session.end_session()
        OfficerLog.objects.create(
            officer=request.user,
            action='parking_session_ended_by_admin',
            details={
                'session_id': str(session.pk),
                'vehicle_id': str(session.vehicle_id),
                'zone_id': str(session.zone_id),
            },
        )
        return JsonResponse({
            'success': True,
            'message': _('Session for plate %(plate)s ended successfully.') % {
                'plate': session.vehicle.license_plate,
            },
        })

class ZoneLiveStatusAjaxView(AdminRequiredMixin, View):
    def get(self, request, zone_id):
        try:
            zone = Zone.objects.select_related('country').get(pk=zone_id)
            active_sessions = ParkingSession.objects.filter(
                zone=zone,
                status=ParkingStatus.ACTIVE
            ).select_related('vehicle', 'parking_slot')

            all_slots = zone.slots.all()

            slots_data = []
            occupied_slots = {session.parking_slot_id: session for session in active_sessions if session.parking_slot_id}
            
            for slot in all_slots:
                if slot.id in occupied_slots:
                    session = occupied_slots[slot.id]
                    slots_data.append({
                        'id': slot.slot_code or str(slot.id),
                        'status': 'occupied',
                        'vehicle': (
                            session.vehicle.license_plate
                            if session.vehicle_id
                            else session.guest_license_plate or 'Guest'
                        )
                    })
                else:
                    slots_data.append({
                        'id': slot.slot_code or str(slot.id),
                        'status': 'available',
                        'vehicle': None
                    })
            
            if not all_slots.exists():
                total_slots = min(100, max(50, active_sessions.count() * 2))
                slots_data = []
                
                for i in range(1, total_slots + 1):
                    if i <= active_sessions.count():
                        session = list(active_sessions)[i-1]
                        slots_data.append({
                            'id': f'S{i:02d}',
                            'status': 'occupied',
                            'vehicle': (
                                session.vehicle.license_plate
                                if session.vehicle_id
                                else session.guest_license_plate or 'Guest'
                            )
                        })
                    else:
                        slots_data.append({
                            'id': f'S{i:02d}',
                            'status': 'available',
                            'vehicle': None
                        })
            
            active_sessions_list = []
            for session in active_sessions:
                duration = timezone.now() - session.start_time
                hours, remainder = divmod(duration.total_seconds(), 3600)
                minutes = int(remainder // 60)
                
                local_start = get_user_local_time(
                    session.vehicle.user if session.vehicle_id else None,
                    session.start_time,
                )
                
                active_sessions_list.append({
                    'vehicle': (
                        session.vehicle.license_plate
                        if session.vehicle_id
                        else session.guest_license_plate or 'Guest'
                    ),
                    'slot': session.parking_slot.slot_code if session.parking_slot else 'N/A',
                    'start_time': local_start.strftime('%H:%M'),
                    'duration': f"{int(hours)}h {int(minutes)}m" if hours > 0 else f"{int(minutes)}m"
                })
            
            occupied_count = len([s for s in slots_data if s['status'] == 'occupied'])
            total_slots_count = len(slots_data)
            
            data = {
                'zone_name': zone.name,
                'total_slots': total_slots_count,
                'occupied_slots': occupied_count,
                'active_sessions': active_sessions.count(),
                'slots': slots_data,
                'active_sessions_list': active_sessions_list,
                'time_zone': zone.country.timezone if zone.country else settings.TIME_ZONE,
            }
            
            return JsonResponse(data)
            
        except Zone.DoesNotExist:
            return JsonResponse({'error': _('Zone not found')}, status=404)
        except Exception as e:
            return JsonResponse({'error': str(e)}, status=500)

class UserSearchAjaxView(AdminRequiredMixin, View):
    def get(self, request):
        query = request.GET.get('q', '').strip()
        users = User.objects.filter(
            Q(first_name__icontains=query) |
            Q(last_name__icontains=query) |
            Q(phone__icontains=query),
            role='driver',
            is_active=True
        )[:10]
        
        results = [{
            'id': user.id,
            'text': f"{user.full_name} ({user.phone})"
        } for user in users]
        
        return JsonResponse({'results': results})

class VehicleByPlateAjaxView(AdminRequiredMixin, View):
    def get(self, request):
        plate = request.GET.get('plate', '').strip()
        if not plate:
            return JsonResponse({'error': _('Plate number required')}, status=400)
        
        try:
            vehicle = Vehicle.objects.get(license_plate__iexact=plate, is_active=True)
            return JsonResponse({
                'vehicle_id': str(vehicle.id),
                'license_plate': vehicle.license_plate,
                'owner': vehicle.user.full_name,
                'make': vehicle.make,
                'model': vehicle.model,
                'color': vehicle.color
            })
        except Vehicle.DoesNotExist:
            return JsonResponse({'error': _('Vehicle not found')}, status=404)

class SlotCreateAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        zone_id = request.POST.get('zone_id')
        slot_code = request.POST.get('slot_code')
        x = int(request.POST.get('x', 0))
        y = int(request.POST.get('y', 0))
        slot_type = request.POST.get('slot_type', 'regular')
        rotation = int(request.POST.get('rotation', 0))
        
        try:
            zone = Zone.objects.get(pk=zone_id)
            slot = ParkingSlot.objects.create(
                zone=zone,
                slot_code=slot_code,
                diagram_x=x,
                diagram_y=y,
                slot_type=slot_type,
                diagram_rotation=rotation
            )
            
            return JsonResponse({
                'success': True,
                'slot': {
                    'id': str(slot.id),
                    'code': slot.slot_code,
                    'x': slot.diagram_x,
                    'y': slot.diagram_y,
                    'type': slot.slot_type,
                    'rotation': slot.diagram_rotation,
                    'status': slot.status
                }
            })
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class SlotDeleteAllAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        zone_id = request.POST.get('zone_id')
        if not zone_id:
            return JsonResponse({'error': _('Zone ID is required')}, status=400)
            
        try:
            zone = Zone.objects.get(pk=zone_id)
            deleted_count, _ = ParkingSlot.objects.filter(
                zone=zone, 
                status='available'
            ).delete()
            
            return JsonResponse({
                'success': True,
                'deleted_count': deleted_count
            })
        except Zone.DoesNotExist:
            return JsonResponse({'error': _('Zone not found')}, status=404)
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class ReservationListView(AdminRequiredMixin, ListView):
    model = Reservation
    template_name = 'reservations/list.html'
    context_object_name = 'reservations'
    paginate_by = 20

    def get_queryset(self):
        queryset = Reservation.objects.select_related('vehicle__user', 'zone', 'parking_slot').all()
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(vehicle__license_plate__icontains=search) |
                Q(payment_reference__icontains=search)
            )
        status = self.request.GET.get('status')
        valid_statuses = {choice[0] for choice in Reservation.STATUS_CHOICES}
        if status in valid_statuses:
            queryset = queryset.filter(status=status)
        elif status:
            messages.error(self.request, _('Invalid reservation status filter.'))
            queryset = queryset.none()
        return queryset.order_by('-created_at')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        selected_country_id = self.request.session.get('selected_country_id')
        country = Country.objects.filter(pk=selected_country_id).first() if selected_country_id else None
        context['currency_symbol'] = (
            (country.currency_symbol or country.currency)
            if country else CURRENCY_SYMBOLS.get(config.currency, '$')
        )
        return context


class GuestSessionListView(AdminRequiredMixin, ListView):
    model = GuestParkingSession
    template_name = 'enforcement/guest_sessions.html'
    context_object_name = 'guest_sessions'
    paginate_by = 20

    def get_queryset(self):
        queryset = GuestParkingSession.objects.select_related(
            'country', 'zone__country', 'zone', 'parking_slot', 'officer'
        ).order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(license_plate__icontains=search) |
                Q(driver_name__icontains=search) |
                Q(driver_phone__icontains=search) |
                Q(zone__name__icontains=search)
            )
        status_filter = self.request.GET.get('status')
        if status_filter in {'active', 'ended', 'overdue', 'cancelled'}:
            queryset = queryset.filter(status=status_filter)
        elif status_filter:
            messages.error(self.request, _('Invalid guest session status filter.'))
            queryset = queryset.none()
        payment_filter = self.request.GET.get('payment')
        if payment_filter in {'pending', 'completed', 'failed', 'free'}:
            queryset = queryset.filter(payment_status=payment_filter)
        elif payment_filter:
            messages.error(self.request, _('Invalid guest session payment filter.'))
            queryset = queryset.none()
        return queryset

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        active_country_id = _active_country_id(self.request)
        queryset = GuestParkingSession.objects.all()
        if active_country_id:
            queryset = queryset.filter(country_id=active_country_id)
        context.update({
            'active_count': queryset.filter(status='active').count(),
            'overdue_count': queryset.filter(
                status='active', planned_end_time__lt=timezone.now()
            ).count(),
            'pending_payment_count': queryset.filter(
                payment_status='pending'
            ).count(),
        })
        return context


class GuestSessionEndView(AdminRequiredMixin, View):
    @transaction.atomic
    def post(self, request, pk):
        session = get_object_or_404(
            GuestParkingSession.objects.select_for_update().select_related('zone', 'parking_slot'),
            pk=pk,
        )
        if session.status != 'active':
            messages.error(request, _('Only active guest sessions can be ended.'))
            return redirect('guest-session-list')

        now = timezone.now()
        elapsed_seconds = max(0, (now - session.start_time).total_seconds())
        billable_hours = max(
            Decimal('0.25'),
            Decimal(str(elapsed_seconds / 3600)),
        )
        session.actual_end_time = now
        session.final_cost = (
            billable_hours * session.zone.get_current_hourly_rate(session.start_time)
        ).quantize(Decimal('0.01'))
        session.status = 'ended'
        session.save(update_fields=['actual_end_time', 'final_cost', 'status', 'updated_at'])
        if session.parking_slot:
            session.parking_slot.status = 'available'
            session.parking_slot.save(update_fields=['status'])
        OfficerLog.objects.create(
            officer=request.user,
            action='guest_session_ended',
            details={
                'guest_session_id': str(session.pk),
                'license_plate': session.license_plate,
                'final_cost': str(session.final_cost),
                'payment_status': session.payment_status,
            },
        )
        messages.success(
            request,
            _('Guest session ended. Payment status remains %(status)s.') % {
                'status': session.get_payment_status_display(),
            },
        )
        return redirect('guest-session-list')


class ChatConversationDetailView(AdminRequiredMixin, DetailView):
    model = ChatConversation
    template_name = 'notifications/chat_detail.html'
    context_object_name = 'chat'

    def get_queryset(self):
        return ChatConversation.objects.select_related(
            'user', 'assigned_agent'
        ).prefetch_related('messages__sender')

    def get(self, request, *args, **kwargs):
        response = super().get(request, *args, **kwargs)
        ChatMessage.objects.filter(
            conversation=self.object,
            is_read=False,
        ).exclude(sender=request.user).update(
            is_read=True,
            read_at=timezone.now(),
        )
        return response

    def post(self, request, *args, **kwargs):
        self.object = self.get_object()
        action = request.POST.get('action')
        if action == 'resolve':
            self.object.status = 'resolved'
            self.object.resolved_at = timezone.now()
            self.object.save(update_fields=['status', 'resolved_at', 'updated_at'])
            messages.success(request, _('Conversation marked as resolved.'))
            return redirect('chat-detail', pk=self.object.pk)
        if action == 'reopen':
            self.object.status = 'in_progress'
            self.object.resolved_at = None
            self.object.save(update_fields=['status', 'resolved_at', 'updated_at'])
            messages.success(request, _('Conversation reopened.'))
            return redirect('chat-detail', pk=self.object.pk)

        content = request.POST.get('content', '').strip()
        if not content:
            messages.error(request, _('Enter a reply before sending.'))
            return redirect('chat-detail', pk=self.object.pk)
        if self.object.status == 'closed':
            messages.error(request, _('Closed conversations cannot receive replies.'))
            return redirect('chat-detail', pk=self.object.pk)
        if len(content) > 5000:
            messages.error(request, _('Replies must be 5,000 characters or fewer.'))
            return redirect('chat-detail', pk=self.object.pk)

        ChatMessage.objects.create(
            conversation=self.object,
            sender=request.user,
            message_type='text',
            content=content,
        )
        self.object.status = 'in_progress'
        self.object.save(update_fields=['status', 'updated_at'])
        messages.success(request, _('Reply sent.'))
        return redirect('chat-detail', pk=self.object.pk)

class RefundListView(AdminRequiredMixin, ListView):
    model = Refund
    template_name = 'payments/refund_list.html'
    context_object_name = 'refunds'
    paginate_by = 20

    def get_queryset(self):
        queryset = Refund.objects.select_related(
            'country', 'original_transaction__country',
            'original_transaction__user', 'original_transaction__payment_method'
        ).order_by('-created_at')
        status_filter = self.request.GET.get('status')
        if status_filter in TransactionStatus.values:
            queryset = queryset.filter(status=status_filter)
        elif status_filter:
            messages.error(self.request, _('Invalid refund status filter.'))
            queryset = queryset.none()
        search = self.request.GET.get('search', '').strip()
        if search:
            query = (
                Q(reason__icontains=search) |
                Q(original_transaction__user__phone__icontains=search) |
                Q(original_transaction__user__email__icontains=search)
            )
            try:
                query |= Q(original_transaction_id=UUID(search))
            except ValueError:
                pass
            queryset = queryset.filter(query)
        return queryset

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        context['currency_symbol'] = CURRENCY_SYMBOLS.get(config.currency, '$')
        return context

class InvoiceListView(AdminRequiredMixin, ListView):
    model = Invoice
    template_name = 'payments/invoice_list.html'
    context_object_name = 'invoices'
    paginate_by = 20

    def get_queryset(self):
        queryset = Invoice.objects.select_related(
            'country', 'transaction__country', 'transaction__user'
        ).order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(invoice_number__icontains=search) |
                Q(transaction__user__phone__icontains=search) |
                Q(transaction__user__email__icontains=search)
            )
        status_filter = self.request.GET.get('status')
        if status_filter in TransactionStatus.values:
            queryset = queryset.filter(transaction__status=status_filter)
        elif status_filter:
            messages.error(self.request, _('Invalid invoice transaction status filter.'))
            queryset = queryset.none()
        return queryset

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        context['currency_symbol'] = CURRENCY_SYMBOLS.get(config.currency, '$')
        return context

class WalletTransactionListView(AdminRequiredMixin, ListView):
    model = WalletTransaction
    template_name = 'payments/wallet_list.html'
    context_object_name = 'transactions'
    paginate_by = 20

    def get_queryset(self):
        queryset = WalletTransaction.objects.select_related(
            'country', 'user', 'related_transaction__country',
            'parking_session__zone__country'
        ).all()
        user_id = self.request.GET.get('user_id')
        if user_id:
            queryset = queryset.filter(user_id=user_id)
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(user__first_name__icontains=search) |
                Q(user__last_name__icontains=search) |
                Q(user__phone__icontains=search) |
                Q(description__icontains=search)
            )
        type_filter = self.request.GET.get('type')
        if type_filter in {choice[0] for choice in WalletTransaction.TRANSACTION_TYPES}:
            queryset = queryset.filter(transaction_type=type_filter)
        elif type_filter:
            messages.error(self.request, _('Invalid wallet transaction type filter.'))
            queryset = queryset.none()
        return queryset.order_by('-created_at')

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        context['currency_symbol'] = CURRENCY_SYMBOLS.get(config.currency, '$')
        context['transaction_types'] = WalletTransaction.TRANSACTION_TYPES
        return context

class OfficerLogListView(AdminRequiredMixin, ListView):
    model = OfficerLog
    template_name = 'enforcement/log_list.html'
    context_object_name = 'logs'
    paginate_by = 30

    def get_queryset(self):
        queryset = OfficerLog.objects.select_related('officer').order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(officer__first_name__icontains=search) |
                Q(officer__last_name__icontains=search) |
                Q(officer__phone__icontains=search) |
                Q(action__icontains=search)
            )
        action = self.request.GET.get('action')
        if action:
            queryset = queryset.filter(action=action)
        return queryset

class OfficerStatusListView(AdminRequiredMixin, ListView):
    model = OfficerStatus
    template_name = 'enforcement/officer_status.html'
    context_object_name = 'statuses'

    def get_queryset(self):
        queryset = OfficerStatus.objects.select_related('officer', 'current_zone').all()
        online = self.request.GET.get('online')
        if online in {'true', 'false'}:
            queryset = queryset.filter(is_online=(online == 'true'))
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(officer__first_name__icontains=search) |
                Q(officer__last_name__icontains=search) |
                Q(officer__phone__icontains=search) |
                Q(current_zone__name__icontains=search)
            )
        return queryset

class QRCodeScanListView(AdminRequiredMixin, ListView):
    model = QRCodeScan
    template_name = 'enforcement/scan_list.html'
    context_object_name = 'scans'
    paginate_by = 20

    def get_queryset(self):
        queryset = QRCodeScan.objects.select_related(
            'officer', 'parking_session__vehicle', 'parking_session__zone'
        ).order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(parking_session__vehicle__license_plate__icontains=search) |
                Q(officer__phone__icontains=search)
            )
        status_filter = self.request.GET.get('status')
        valid_statuses = {choice[0] for choice in QRCodeScan._meta.get_field('scan_status').choices}
        if status_filter in valid_statuses:
            queryset = queryset.filter(scan_status=status_filter)
        elif status_filter:
            messages.error(self.request, _('Invalid QR scan status filter.'))
            queryset = queryset.none()
        return queryset

class LoyaltyAccountListView(AdminRequiredMixin, ListView):
    model = LoyaltyAccount
    template_name = 'rewards/loyalty_list.html'
    context_object_name = 'accounts'
    paginate_by = 20

    def get_queryset(self):
        queryset = LoyaltyAccount.objects.select_related('user').order_by('-balance')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(user__first_name__icontains=search) |
                Q(user__last_name__icontains=search) |
                Q(user__phone__icontains=search)
            )
        return queryset

class PointTransactionListView(AdminRequiredMixin, ListView):
    model = PointTransaction
    template_name = 'rewards/point_transactions.html'
    context_object_name = 'transactions'
    paginate_by = 30

    def get_queryset(self):
        queryset = PointTransaction.objects.select_related('account__user').order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(account__user__first_name__icontains=search) |
                Q(account__user__last_name__icontains=search) |
                Q(account__user__phone__icontains=search) |
                Q(description__icontains=search)
            )
        return queryset

class NotificationEventListView(AdminRequiredMixin, ListView):
    model = NotificationEvent
    template_name = 'notifications/event_list.html'
    context_object_name = 'events'
    paginate_by = 30

    def get_queryset(self):
        queryset = NotificationEvent.objects.select_related('user').order_by('-created_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(user__phone__icontains=search) |
                Q(user__first_name__icontains=search) |
                Q(user__last_name__icontains=search) |
                Q(title__icontains=search) |
                Q(message__icontains=search)
            )
        category = self.request.GET.get('category')
        if category in {choice[0] for choice in NotificationEvent.CATEGORIES}:
            queryset = queryset.filter(category=category)
        unread = self.request.GET.get('unread')
        if unread in {'true', 'false'}:
            queryset = queryset.filter(is_read=(unread == 'false'))
        return queryset

class ChatConversationListView(AdminRequiredMixin, ListView):
    model = ChatConversation
    template_name = 'notifications/chat_list.html'
    context_object_name = 'conversations'
    paginate_by = 20

    def get_queryset(self):
        queryset = ChatConversation.objects.select_related('user', 'assigned_agent').order_by('-updated_at')
        search = self.request.GET.get('search', '').strip()
        if search:
            queryset = queryset.filter(
                Q(subject__icontains=search) |
                Q(user__first_name__icontains=search) |
                Q(user__last_name__icontains=search) |
                Q(user__phone__icontains=search)
            )
        status_filter = self.request.GET.get('status')
        if status_filter in {'open', 'in_progress', 'resolved', 'closed'}:
            queryset = queryset.filter(status=status_filter)
        elif status_filter:
            messages.error(self.request, _('Invalid conversation status filter.'))
            queryset = queryset.none()
        return queryset

class SystemSettingsView(AdminRequiredMixin, TemplateView):
    template_name = 'settings/config.html'

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        config = SystemConfiguration.get_config()
        context['config'] = config
        context['form'] = kwargs.get('form') or SystemConfigurationForm(instance=config)
        context['gateways'] = PaymentGatewayConfig.objects.all()
        return context

    def post(self, request, *args, **kwargs):
        config = SystemConfiguration.get_config()
        form = SystemConfigurationForm(request.POST, instance=config)
        if form.is_valid():
            form.save()
            messages.success(request, _('System configuration saved.'))
            return redirect('system-settings')
        messages.error(request, _('Please correct the configuration fields below.'))
        return self.render_to_response(self.get_context_data(form=form))

class SlotUpdateAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        slot_id = request.POST.get('slot_id')
        x = int(request.POST.get('x', 0))
        y = int(request.POST.get('y', 0))
        rotation = int(request.POST.get('rotation', 0))
        
        try:
            slot = ParkingSlot.objects.get(pk=slot_id)
            slot.diagram_x = x
            slot.diagram_y = y
            slot.diagram_rotation = rotation
            slot.save()
            
            return JsonResponse({'success': True})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class SlotDeleteAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        slot_id = request.POST.get('slot_id')
        
        try:
            slot = ParkingSlot.objects.get(pk=slot_id)
            slot.delete()
            return JsonResponse({'success': True})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class SlotDeleteAllAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        zone_id = request.POST.get('zone_id')
        
        try:
            zone = Zone.objects.get(pk=zone_id)
            deleted_count = zone.slots.filter(status='available').delete()[0]
            return JsonResponse({'success': True, 'deleted_count': deleted_count})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class BoundaryCreateAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        import json
        zone_id = request.POST.get('zone_id')
        name = request.POST.get('name')
        points = json.loads(request.POST.get('points', '[]'))
        boundary_type = request.POST.get('boundary_type', 'outer')
        color = request.POST.get('color', '#007bff')
        
        try:
            from apps.parking.models import ZoneBoundary
            zone = Zone.objects.get(pk=zone_id)
            boundary = ZoneBoundary.objects.create(
                zone=zone,
                name=name,
                points=points,
                boundary_type=boundary_type,
                color=color
            )
            
            return JsonResponse({
                'success': True,
                'boundary': {
                    'id': str(boundary.id),
                    'name': boundary.name,
                    'points': boundary.points,
                    'type': boundary.boundary_type,
                    'color': boundary.color
                }
            })
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class EntranceCreateAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        zone_id = request.POST.get('zone_id')
        name = request.POST.get('name')
        x = int(request.POST.get('x', 0))
        y = int(request.POST.get('y', 0))
        entrance_type = request.POST.get('entrance_type', 'both')
        
        try:
            from apps.parking.models import ZoneEntrance
            zone = Zone.objects.get(pk=zone_id)
            entrance = ZoneEntrance.objects.create(
                zone=zone,
                name=name,
                diagram_x=x,
                diagram_y=y,
                entrance_type=entrance_type
            )
            
            return JsonResponse({
                'success': True,
                'entrance': {
                    'id': str(entrance.id),
                    'name': entrance.name,
                    'x': entrance.diagram_x,
                    'y': entrance.diagram_y,
                    'type': entrance.entrance_type
                }
            })
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class DrivePathCreateAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        import json
        zone_id = request.POST.get('zone_id')
        name = request.POST.get('name')
        points = json.loads(request.POST.get('points', '[]'))
        path_type = request.POST.get('path_type', 'main')
        color = request.POST.get('color', '#6c757d')
        
        try:
            from apps.parking.models import DrivePath
            zone = Zone.objects.get(pk=zone_id)
            drive_path = DrivePath.objects.create(
                zone=zone,
                name=name,
                points=points,
                path_type=path_type,
                color=color
            )
            
            return JsonResponse({
                'success': True,
                'drive_path': {
                    'id': str(drive_path.id),
                    'name': drive_path.name,
                    'points': drive_path.points,
                    'type': drive_path.path_type,
                    'color': drive_path.color
                }
            })
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})
            
class BoundaryUpdateAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        import json
        boundary_id = request.POST.get('boundary_id')
        points = json.loads(request.POST.get('points', '[]'))
        
        try:
            from apps.parking.models import ZoneBoundary
            boundary = ZoneBoundary.objects.get(pk=boundary_id)
            boundary.points = points
            boundary.save()
            return JsonResponse({'success': True})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class BoundaryDeleteAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        boundary_id = request.POST.get('boundary_id')
        
        try:
            from apps.parking.models import ZoneBoundary
            boundary = ZoneBoundary.objects.get(pk=boundary_id)
            boundary.delete()
            return JsonResponse({'success': True})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class DrivePathUpdateAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        import json
        path_id = request.POST.get('path_id')
        points = json.loads(request.POST.get('points', '[]'))
        
        try:
            from apps.parking.models import DrivePath
            drive_path = DrivePath.objects.get(pk=path_id)
            drive_path.points = points
            drive_path.save()
            return JsonResponse({'success': True})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class DrivePathDeleteAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        path_id = request.POST.get('path_id')
        
        try:
            from apps.parking.models import DrivePath
            drive_path = DrivePath.objects.get(pk=path_id)
            drive_path.delete()
            return JsonResponse({'success': True})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})

class EntranceDeleteAjaxView(AdminRequiredMixin, View):
    def post(self, request):
        entrance_id = request.POST.get('entrance_id')
        
        try:
            from apps.parking.models import ZoneEntrance
            entrance = ZoneEntrance.objects.get(pk=entrance_id)
            entrance.delete()
            return JsonResponse({'success': True})
        except Exception as e:
            return JsonResponse({'success': False, 'error': str(e)})