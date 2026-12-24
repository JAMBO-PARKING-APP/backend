from django.views.generic import TemplateView
from django.contrib.auth.mixins import LoginRequiredMixin, UserPassesTestMixin
from django.utils import timezone
from django.utils.translation import gettext as _
from django.utils.dateparse import parse_date
from django.utils.dateparse import parse_datetime
from django.contrib import messages
from django.http import HttpResponse
from django.core.cache import cache
from django.db import connection, DatabaseError
from django.db.models import Sum, Count, Q
from django.db.models.functions import TruncDate, ExtractHour
from django.conf import settings
from datetime import timedelta
from decimal import Decimal
from uuid import UUID
from time import perf_counter
import shutil
import csv
import json
import logging
from apps.common.constants import CURRENCY_SYMBOLS, TransactionStatus, ParkingStatus
from apps.common.constants import UserRole
from apps.common.models import Country, SystemConfiguration
from apps.parking.models import ParkingSession, Zone
from apps.payments.models import Transaction
from apps.enforcement.models import Violation
from apps.common.tasks import check_system_health

logger = logging.getLogger(__name__)

class AdminRequiredMixin(UserPassesTestMixin):
    def test_func(self):
        return self.request.user.is_authenticated and (
            self.request.user.is_superuser or
            self.request.user.role in {UserRole.ADMIN, UserRole.OFFICER}
        )

class RevenueReportView(LoginRequiredMixin, AdminRequiredMixin, TemplateView):
    template_name = 'analytics/revenue_report.html'

    def get(self, request, *args, **kwargs):
        if request.GET.get('format') == 'csv':
            context = self.get_context_data()
            response = HttpResponse(content_type='text/csv')
            response['Content-Disposition'] = 'attachment; filename="parking-revenue-report.csv"'
            writer = csv.writer(response)
            writer.writerow(['Date', 'Completed sessions', 'Transaction revenue', 'Revenue per session', 'Violations'])
            for row in context['daily_data']:
                writer.writerow([
                    row['date'].isoformat(),
                    row['sessions'],
                    row['revenue'],
                    row['avg_revenue'],
                    row['violations'],
                ])
            return response
        return super().get(request, *args, **kwargs)

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        today = timezone.localdate()
        start_date_str = self.request.GET.get('start_date')
        end_date_str = self.request.GET.get('end_date')

        start_date = parse_date(start_date_str) if start_date_str else today - timedelta(days=30)
        end_date = parse_date(end_date_str) if end_date_str else today
        valid_filters = True
        if not start_date or not end_date:
            messages.error(self.request, _('Enter valid start and end dates.'))
            valid_filters = False
            start_date = start_date or today - timedelta(days=30)
            end_date = end_date or today
        if start_date > end_date:
            messages.error(self.request, _('The start date must be on or before the end date.'))
            valid_filters = False
        if (end_date - start_date).days > 365:
            messages.error(self.request, _('Revenue reports are limited to a maximum range of 366 days.'))
            valid_filters = False

        selected_country_id = self.request.session.get('selected_country_id')
        transactions = Transaction.objects.filter(
            status=TransactionStatus.COMPLETED,
            created_at__date__range=(start_date, end_date),
        )
        sessions = ParkingSession.objects.filter(
            status=ParkingStatus.COMPLETED,
            actual_end_time__date__range=(start_date, end_date),
        )
        violations = Violation.objects.filter(
            created_at__date__range=(start_date, end_date),
        )
        zones = Zone.objects.filter(is_active=True).order_by('name')
        if selected_country_id:
            transactions = transactions.filter(country_id=selected_country_id)
            sessions = sessions.filter(country_id=selected_country_id)
            violations = violations.filter(country_id=selected_country_id)
            zones = zones.filter(country_id=selected_country_id)

        zone_id = self.request.GET.get('zone', '').strip()
        selected_zone = None
        if zone_id:
            try:
                selected_zone = zones.filter(pk=UUID(zone_id)).first()
            except ValueError:
                selected_zone = None
            if selected_zone is None:
                messages.error(self.request, _('Select a valid parking zone.'))
                valid_filters = False
        if selected_zone:
            transactions = transactions.filter(
                Q(parking_session__zone=selected_zone) |
                Q(reservation__zone=selected_zone)
            )
            sessions = sessions.filter(zone=selected_zone)
            violations = violations.filter(zone=selected_zone)

        if not valid_filters:
            transactions = transactions.none()
            sessions = sessions.none()
            violations = violations.none()

        context['start_date'] = start_date
        context['end_date'] = end_date

        total_revenue = transactions.aggregate(total=Sum('amount'))['total'] or Decimal('0')
        total_sessions = sessions.count()
        total_violations = violations.count()
        avg_revenue_per_session = (
            total_revenue / total_sessions if total_sessions else Decimal('0')
        )
        context.update({
            'total_revenue': total_revenue,
            'total_sessions': total_sessions,
            'total_violations': total_violations,
            'avg_revenue_per_session': avg_revenue_per_session,
            'zones': zones,
            'selected_zone': selected_zone,
        })

        revenue_by_day = {
            row['day']: float(row['total'] or 0)
            for row in transactions.annotate(day=TruncDate('created_at')).values('day').annotate(
                total=Sum('amount')
            )
        }
        sessions_by_day = {
            row['day']: row['total']
            for row in sessions.annotate(day=TruncDate('actual_end_time')).values('day').annotate(
                total=Count('id')
            )
        }
        violations_by_day = {
            row['day']: row['total']
            for row in violations.annotate(day=TruncDate('created_at')).values('day').annotate(
                total=Count('id')
            )
        }
        daily_data = []
        chart_labels, chart_revenue, chart_sessions = [], [], []
        report_date = start_date
        while valid_filters and report_date <= end_date:
            daily_sessions = sessions_by_day.get(report_date, 0)
            daily_revenue = revenue_by_day.get(report_date, 0)
            daily_data.append({
                'date': report_date,
                'sessions': daily_sessions,
                'revenue': daily_revenue,
                'avg_revenue': daily_revenue / daily_sessions if daily_sessions else 0,
                'violations': violations_by_day.get(report_date, 0),
                'share': daily_revenue * 100 / float(total_revenue) if total_revenue else 0,
            })
            chart_labels.append(report_date.strftime('%Y-%m-%d'))
            chart_revenue.append(daily_revenue)
            chart_sessions.append(daily_sessions)
            report_date += timedelta(days=1)
        context['daily_data'] = daily_data
        context['chart_labels'] = json.dumps(chart_labels)
        context['chart_revenue'] = json.dumps(chart_revenue)
        context['chart_sessions'] = json.dumps(chart_sessions)

        zone_revenue = {}
        for row in transactions.filter(parking_session__zone__isnull=False).values(
            'parking_session__zone_id', 'parking_session__zone__name'
        ).annotate(total=Sum('amount')):
            zone_id = row['parking_session__zone_id']
            entry = zone_revenue.setdefault(zone_id, {'zone__name': row['parking_session__zone__name'], 'zone_rev': 0})
            entry['zone_rev'] += float(row['total'] or 0)
        for row in transactions.filter(reservation__zone__isnull=False).values(
            'reservation__zone_id', 'reservation__zone__name'
        ).annotate(total=Sum('amount')):
            zone_id = row['reservation__zone_id']
            entry = zone_revenue.setdefault(zone_id, {'zone__name': row['reservation__zone__name'], 'zone_rev': 0})
            entry['zone_rev'] += float(row['total'] or 0)
        top_zones = sorted(
            zone_revenue.values(),
            key=lambda row: row['zone_rev'],
            reverse=True,
        )[:5]
        for row in top_zones:
            row['percentage'] = round(row['zone_rev'] * 100 / float(total_revenue), 1) if total_revenue else 0
        context['top_zones'] = top_zones

        payment_methods = transactions.values('payment_method__gateway').annotate(total=Sum('amount')).order_by('-total')
        context['payment_method_data'] = json.dumps({
            'labels': [row['payment_method__gateway'] or 'Unknown' for row in payment_methods],
            'datasets': [{
                'data': [float(row['total'] or 0) for row in payment_methods],
                'backgroundColor': ['#1ABB9C', '#066FD1', '#2FB344', '#F59F00', '#D63939', '#4263EB'],
            }],
        })
        sessions_by_hour = sessions.annotate(hour=ExtractHour('start_time')).values('hour').annotate(total=Count('id'))
        hour_counts = {row['hour']: row['total'] for row in sessions_by_hour}
        context['session_distribution_data'] = json.dumps({
            'labels': [f'{hour:02d}:00' for hour in range(24)],
            'datasets': [{
                'label': _('Sessions'),
                'data': [hour_counts.get(hour, 0) for hour in range(24)],
                'backgroundColor': '#1ABB9C',
            }],
        })

        config = SystemConfiguration.get_config()
        selected_country = Country.objects.filter(pk=selected_country_id).first() if selected_country_id else None
        context['currency_symbol'] = (
            (selected_country.currency_symbol or selected_country.currency)
            if selected_country else CURRENCY_SYMBOLS.get(config.currency, '$')
        )
        context['chart_currency_label'] = context['currency_symbol']
        return context

class SystemHealthView(LoginRequiredMixin, AdminRequiredMixin, TemplateView):
    template_name = 'analytics/system_health_status.html'
    
    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        health_status = check_system_health()

        started = perf_counter()
        database_response_ms = None
        try:
            with connection.cursor() as cursor:
                cursor.execute('SELECT 1')
                cursor.fetchone()
            database_response_ms = round((perf_counter() - started) * 1000, 1)
        except DatabaseError:
            logger.exception('System health database probe failed.')
            health_status['database'] = False

        heartbeat = None
        heartbeat_age_seconds = None
        try:
            heartbeat = cache.get('celery_heartbeat')
        except Exception:
            logger.exception('System health could not read the Celery heartbeat.')
        heartbeat_at = heartbeat.get('timestamp') if isinstance(heartbeat, dict) else None
        heartbeat_time = None
        if heartbeat_at:
            heartbeat_time = parse_datetime(heartbeat_at)
            if heartbeat_time:
                if timezone.is_naive(heartbeat_time):
                    heartbeat_time = timezone.make_aware(heartbeat_time)
                heartbeat_age_seconds = max(
                    0, (timezone.now() - heartbeat_time).total_seconds()
                )
        health_status['celery'] = (
            heartbeat_age_seconds is not None and heartbeat_age_seconds <= 180
        )
        email_backend = str(getattr(settings, 'EMAIL_BACKEND', '') or '')
        health_status['email'] = bool(
            email_backend.endswith('console.EmailBackend') or getattr(settings, 'EMAIL_HOST', '')
        )

        total_bytes = free_bytes = None
        try:
            disk_usage = shutil.disk_usage(settings.BASE_DIR)
            total_bytes = disk_usage.total
            free_bytes = disk_usage.free
        except OSError:
            logger.exception('System health disk probe failed.')

        if not health_status.get('database'):
            health_status['status'] = 'critical'
        elif (
            not health_status.get('redis') or
            not health_status.get('celery') or
            not health_status.get('email') or
            (health_status.get('disk_usage') or 0) >= 90
        ):
            health_status['status'] = 'warning'
        else:
            health_status['status'] = 'healthy'

        context['health'] = health_status
        context['last_checked'] = timezone.now()
        context['database_response_ms'] = database_response_ms
        context['celery_heartbeat_at'] = heartbeat_time
        context['celery_heartbeat_age'] = heartbeat_age_seconds
        context['disk_total_bytes'] = total_bytes
        context['disk_free_bytes'] = free_bytes
        return context
