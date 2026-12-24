from django.db import models
from django.core.exceptions import ValidationError
from django.utils import timezone
from django.utils.translation import gettext_lazy as _
from decimal import Decimal
from apps.common.models import BaseModel, RegionalModel
from apps.common.constants import ParkingStatus, SlotStatus

class PricingRuleType(models.TextChoices):
    TIME_BASED = 'time_based', _('Time Based')
    DEMAND_BASED = 'demand_based', _('Demand Based')
    SPECIAL_EVENT = 'special_event', _('Special Event')

class PricingRule(RegionalModel, BaseModel):
    """Base pricing rule model for dynamic pricing"""
    zone = models.ForeignKey('Zone', on_delete=models.CASCADE, related_name='pricing_rules')
    rule_type = models.CharField(max_length=20, choices=PricingRuleType.choices)
    name = models.CharField(max_length=100, help_text=_("Descriptive name for this pricing rule"))
    description = models.TextField(blank=True, help_text=_("Optional description of when this rule applies"))
    hourly_rate = models.DecimalField(max_digits=12, decimal_places=2, help_text=_("Rate to apply when this rule is active"))
    is_active = models.BooleanField(default=True, help_text=_("Whether this rule is currently active"))
    priority = models.IntegerField(default=0, help_text=_("Higher priority rules override lower ones (0-100)"))

    class Meta:
        ordering = ['-priority', '-created_at']
        indexes = [
            models.Index(fields=['zone', 'rule_type', 'is_active']),
            models.Index(fields=['zone', 'priority']),
        ]

    def __str__(self):
        return f"{self.zone.name} - {self.name}"

    def is_applicable(self, current_time=None):
        """Check if this rule applies at the given time. Override in subclasses."""
        return self.is_active

class TimeBasedPricingRule(PricingRule):
    """Pricing rule based on time of day/week"""
    start_time = models.TimeField(help_text=_("Start time for this rate (HH:MM format)"))
    end_time = models.TimeField(help_text=_("End time for this rate (HH:MM format)"))
    days_of_week = models.JSONField(default=list, help_text=_("List of days this rule applies (0=Monday, 6=Sunday)"))

    def is_applicable(self, current_time=None):
        if not super().is_applicable():
            return False

        if current_time is None:
            current_time = timezone.now()

        current_time_only = current_time.time()
        current_day = current_time.weekday()

        if self.days_of_week and current_day not in self.days_of_week:
            return False

        if self.start_time <= self.end_time:
            return self.start_time <= current_time_only <= self.end_time
        else:
            return current_time_only >= self.start_time or current_time_only <= self.end_time

class DemandBasedPricingRule(PricingRule):
    """Pricing rule based on zone occupancy"""
    occupancy_threshold = models.DecimalField(max_digits=5, decimal_places=2, help_text=_("Occupancy percentage threshold (0-100)"))
    comparison = models.CharField(max_length=10, choices=[
        ('gte', _('Greater than or equal')),
        ('lte', _('Less than or equal')),
    ], default='gte', help_text=_("How to compare current occupancy with threshold"))

    def is_applicable(self, current_time=None):
        if not super().is_applicable():
            return False

        zone = self.zone
        total_slots = zone.total_slots
        if total_slots == 0:
            return False

        active_sessions = zone.sessions.filter(status=ParkingStatus.ACTIVE).count()
        occupancy_percentage = (active_sessions / total_slots) * 100

        if self.comparison == 'gte':
            return occupancy_percentage >= self.occupancy_threshold
        else:
            return occupancy_percentage <= self.occupancy_threshold

class SpecialEventPricingRule(PricingRule):
    """Pricing rule for special events or holidays"""
    start_datetime = models.DateTimeField(help_text=_("When this special pricing starts"))
    end_datetime = models.DateTimeField(help_text=_("When this special pricing ends"))

    def is_applicable(self, current_time=None):
        if not super().is_applicable():
            return False

        if current_time is None:
            current_time = timezone.now()

        return self.start_datetime <= current_time <= self.end_datetime

class ZoneType(models.TextChoices):
    COMPANY = 'company', _('Company')
    PRIVATE = 'private', _('Private')
    EVENT = 'event', _('Event / Special Occasion')

class Zone(RegionalModel, BaseModel):
    name = models.CharField(max_length=100)
    description = models.TextField(blank=True)
    operator_name = models.CharField(max_length=150, blank=True)
    map_polygon = models.JSONField(default=list, blank=True)
    hourly_rate = models.DecimalField(max_digits=12, decimal_places=2)
    owner = models.ForeignKey('accounts.User', on_delete=models.SET_NULL, null=True, blank=True, related_name='owned_zones', help_text=_("Owner for private parking zones"))
    zone_type = models.CharField(max_length=20, choices=ZoneType.choices, default=ZoneType.COMPANY)
    commission_rate = models.DecimalField(max_digits=5, decimal_places=2, default=Decimal('10.00'), help_text=_("Company commission percentage (e.g., 10 for 10%)"))
    max_duration_hours = models.IntegerField(default=24)
    total_slots = models.IntegerField(default=0, help_text=_("Total number of parking slots in this zone"))
    code = models.CharField(max_length=20, unique=True, null=True, blank=True, help_text=_("Short unique code for the zone (e.g. JB01)"))
    is_active = models.BooleanField(default=True, db_index=True)
    supports_dynamic_pricing = models.BooleanField(default=False, help_text=_("Toggle dynamic pricing for this zone"))
    supports_reservations = models.BooleanField(default=True, help_text=_("Toggle if this zone supports reservations"))
    supports_anpr = models.BooleanField(default=False)
    supports_ev = models.BooleanField(default=False)
    latitude = models.DecimalField(max_digits=9, decimal_places=6)
    longitude = models.DecimalField(max_digits=9, decimal_places=6)
    radius_meters = models.IntegerField(default=100)
    zone_image = models.ImageField(upload_to='zones/images/', null=True, blank=True, 
                                  help_text=_("Photo of the actual parking zone"))
    diagram_image = models.ImageField(upload_to='zones/diagrams/', null=True, blank=True,
                                     help_text=_("Parking layout diagram (like airplane seat map)"))
    diagram_width = models.IntegerField(default=800, help_text=_("Diagram width in pixels"))
    diagram_height = models.IntegerField(default=600, help_text=_("Diagram height in pixels"))
    
    def save(self, *args, **kwargs):
        is_new = self._state.adding
        super().save(*args, **kwargs)
        
        if self.total_slots > 0:
            current_slots = self.slots.count()
            if current_slots < self.total_slots:
                slots_to_create = [
                    ParkingSlot(
                        zone=self,
                        slot_code=f"{(self.code or self.name[:3].upper())}-{i:03d}"
                    ) for i in range(current_slots + 1, self.total_slots + 1)
                    if not ParkingSlot.objects.filter(zone=self, slot_code=f"{(self.code or self.name[:3].upper())}-{i:03d}").exists()
                ]
                if slots_to_create:
                    ParkingSlot.objects.bulk_create(slots_to_create)

    def __str__(self):
        return self.name

    @property
    def available_slots_count(self):
        return self.slots.filter(status=SlotStatus.AVAILABLE).count()

    @property
    def active_sessions_count(self):
        """Get number of active parking sessions in this zone"""
        return self.sessions.filter(status=ParkingStatus.ACTIVE).count()

    @property
    def available_slots(self):
        """Calculate available slots based on active sessions, confirmed reservations and capacity"""
        now = timezone.now()
        confirmed_res = self.reservations.filter(
            status='confirmed',
            reserved_from__lte=now,
            reserved_until__gt=now
        ).count()
        return max(0, self.capacity - self.active_sessions_count - confirmed_res)

    @property
    def occupied_slots(self):
        """Calculate occupied slots based on active sessions"""
        return self.active_sessions_count

    @property
    def total_slots_count(self):
        return self.slots.count()

    @property
    def capacity(self):
        """Get the total capacity - either from configured total_slots or actual slot count"""
        if self.total_slots > 0:
            return self.total_slots
        return self.total_slots_count

    @property
    def occupancy_rate(self):
        capacity = self.capacity
        if capacity == 0:
            return 0
        occupied = self.occupied_slots
        return (occupied / capacity) * 100

    def get_current_hourly_rate(self, current_time=None):
        """
        Get the current hourly rate for this zone, considering dynamic pricing rules.
        Returns the base hourly_rate if dynamic pricing is disabled or no rules apply.
        """
        if not self.supports_dynamic_pricing:
            return self.hourly_rate

        if current_time is None:
            current_time = timezone.now()

        applicable_rules = []
        for rule in self.pricing_rules.filter(is_active=True).order_by('-priority'):
            if rule.is_applicable(current_time):
                applicable_rules.append(rule)

        if applicable_rules:
            return applicable_rules[0].hourly_rate

        return self.hourly_rate
    
    @property
    def google_maps_url(self):
        """Returns a Google Maps navigation URL for this zone."""
        if self.latitude and self.longitude:
            return f"https://www.google.com/maps/dir/?api=1&destination={self.latitude},{self.longitude}"
        return None

    @property
    def is_reservable(self):
        return self.supports_reservations and self.zone_type in {
            ZoneType.PRIVATE,
            ZoneType.EVENT,
        }

    class Meta:
        ordering = ['name']
        indexes = [
            models.Index(fields=['country'], name='prk_zone_cntry_idx'),
            models.Index(fields=['created_at'], name='prk_zone_created_idx'),
            models.Index(fields=['code'], name='prk_zone_code_idx'),
            models.Index(fields=['is_active', 'country'], name='prk_zone_act_cnt_idx'),
        ]

class ParkingSlot(BaseModel):
    zone = models.ForeignKey(Zone, on_delete=models.CASCADE, related_name='slots')
    slot_code = models.CharField(max_length=10)
    status = models.CharField(max_length=20, choices=SlotStatus.choices, default=SlotStatus.AVAILABLE, db_index=True)
    diagram_x = models.IntegerField(default=0, help_text=_("X position on diagram"))
    diagram_y = models.IntegerField(default=0, help_text=_("Y position on diagram"))
    diagram_width = models.IntegerField(default=40, help_text=_("Slot width on diagram"))
    diagram_height = models.IntegerField(default=80, help_text=_("Slot height on diagram"))
    diagram_rotation = models.IntegerField(default=0, help_text=_("Rotation angle in degrees"))
    slot_type = models.CharField(max_length=20, choices=[
        ('regular', _('Regular')),
        ('disabled', _('Disabled')),
        ('electric', _('Electric Vehicle')),
        ('compact', _('Compact')),
        ('motorcycle', _('Motorcycle')),
    ], default='regular', db_index=True)
    
    class Meta:
        unique_together = ['zone', 'slot_code']
        indexes = [
            models.Index(fields=['zone'], name='prk_slot_zone_idx'),
            models.Index(fields=['zone', 'status'], name='prk_slot_z_stat_idx'),
            models.Index(fields=['slot_type'], name='prk_slot_type_idx'),
            models.Index(fields=['zone', 'slot_type', 'status'], name='prk_slot_z_t_s_idx'),
        ]

    def __str__(self):
        return f"{self.zone.name} - {self.slot_code}"

class ZoneBoundary(BaseModel):
    zone = models.ForeignKey(Zone, on_delete=models.CASCADE, related_name='boundaries')
    name = models.CharField(max_length=50)
    points = models.JSONField(help_text=_("Array of {x, y} coordinates defining the boundary"))
    boundary_type = models.CharField(max_length=20, choices=[
        ('outer', _('Outer Boundary')),
        ('inner', _('Inner Boundary')),
        ('restricted', _('Restricted Area')),
    ], default='outer')
    color = models.CharField(max_length=7, default='#007bff')
    
    def __str__(self):
        return f"{self.zone.name} - {self.name}"

class ZoneEntrance(BaseModel):
    zone = models.ForeignKey(Zone, on_delete=models.CASCADE, related_name='entrances')
    name = models.CharField(max_length=50)
    diagram_x = models.IntegerField()
    diagram_y = models.IntegerField()
    width = models.IntegerField(default=60)
    height = models.IntegerField(default=20)
    entrance_type = models.CharField(max_length=20, choices=[
        ('entry', _('Entry Only')),
        ('exit', _('Exit Only')),
        ('both', _('Entry/Exit')),
    ], default='both')
    
    def __str__(self):
        return f"{self.zone.name} - {self.name}"

class DrivePath(BaseModel):
    zone = models.ForeignKey(Zone, on_delete=models.CASCADE, related_name='drive_paths')
    name = models.CharField(max_length=50)
    points = models.JSONField(help_text=_("Array of {x, y} coordinates defining the path"))
    width = models.IntegerField(default=30, help_text=_("Path width in pixels"))
    path_type = models.CharField(max_length=20, choices=[
        ('main', _('Main Drive')),
        ('lane', _('Parking Lane')),
        ('oneway', _('One Way')),
    ], default='main')
    color = models.CharField(max_length=7, default='#6c757d')
    
    def __str__(self):
        return f"{self.zone.name} - {self.name}"

class ParkingSession(RegionalModel, BaseModel):
    PROFILE_CHOICES = [
        ('private', _('Private')),
        ('business', _('Business')),
    ]

    vehicle = models.ForeignKey('accounts.Vehicle', on_delete=models.CASCADE, related_name='parking_sessions', null=True, blank=True)
    guest_license_plate = models.CharField(max_length=20, null=True, blank=True, help_text=_("Plate number for non-app users"))
    zone = models.ForeignKey(Zone, on_delete=models.CASCADE, related_name='sessions')
    parking_slot = models.ForeignKey(ParkingSlot, on_delete=models.SET_NULL, null=True, blank=True)
    start_time = models.DateTimeField(default=timezone.now, db_index=True)
    planned_end_time = models.DateTimeField()
    actual_end_time = models.DateTimeField(null=True, blank=True, db_index=True)
    status = models.CharField(max_length=20, choices=ParkingStatus.choices, default=ParkingStatus.ACTIVE, db_index=True)
    profile_type = models.CharField(max_length=10, choices=PROFILE_CHOICES, default='private')
    user_note = models.TextField(blank=True)
    estimated_cost = models.DecimalField(max_digits=12, decimal_places=2)
    final_cost = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    can_extend = models.BooleanField(default=True, help_text=_("Whether this session can be extended or is constrained by an upcoming reservation"))
    auto_extend_enabled = models.BooleanField(default=False, help_text=_("Allow automatic 1-hour extension if funds are available"))

    @property
    def is_overdue(self):
        """Check if session is currently active but passed planned end time"""
        if self.status != ParkingStatus.ACTIVE:
            return False
        return timezone.now() > self.planned_end_time

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=['vehicle'],
                condition=models.Q(status=ParkingStatus.ACTIVE, vehicle__isnull=False),
                name='one_active_session_per_vehicle'
            ),
            models.UniqueConstraint(
                fields=['guest_license_plate'],
                condition=models.Q(status=ParkingStatus.ACTIVE, guest_license_plate__isnull=False),
                name='one_active_session_per_guest'
            )
        ]
        indexes = [
            models.Index(fields=['vehicle_id', 'status']),
            models.Index(fields=['status', 'start_time']),
            models.Index(fields=['zone_id', 'status']),
            models.Index(fields=['vehicle'], name='prk_sess_veh_idx'),
            models.Index(fields=['actual_end_time'], name='prk_sess_end_idx'),
            models.Index(fields=['created_at'], name='prk_sess_created_idx'),
            models.Index(fields=['status', 'planned_end_time'], name='prk_sess_stat_end_idx'),
            models.Index(fields=['start_time', 'status'], name='prk_sess_start_stat_idx'),
            models.Index(fields=['planned_end_time'], name='prk_sess_plan_end_idx'),
        ]

    def __str__(self):
        plate = self.vehicle.license_plate if self.vehicle else self.guest_license_plate
        return f"{plate} - {self.zone.name}"

        if self.parking_slot and self.parking_slot.zone != self.zone:
            raise ValidationError(_("Parking slot must belong to the selected zone"))

    def save(self, *args, **kwargs):
        if self.zone and not self.country:
            self.country = self.zone.country
        super().save(*args, **kwargs)

    @property
    def duration_minutes(self):
        end_time = self.actual_end_time or timezone.now()
        return int((end_time - self.start_time).total_seconds() / 60)

    def calculate_cost(self):
        """
        Calculate cost using decimal hours, allow sub-hour durations with a minimum
        of 0.25 hours (15 minutes). Uses dynamic pricing if enabled.
        """
        end_time = self.actual_end_time or timezone.now()
        duration_seconds = (end_time - self.start_time).total_seconds()
        duration_hours = Decimal(str(duration_seconds / 3600))
        if duration_hours < Decimal('0.25'):
            duration_hours = Decimal('0.25')
        current_rate = self.zone.get_current_hourly_rate(self.start_time)
        cost = (duration_hours * current_rate).quantize(Decimal('0.01'))
        return cost

    def end_session(self):
        from decimal import Decimal
        from apps.payments.models import WalletTransaction
        from apps.notifications.notification_triggers import notify_wallet_refund
        
        self.actual_end_time = timezone.now()
        self.final_cost = self.calculate_cost()
        
        refund_amount = Decimal('0')
        if self.estimated_cost > self.final_cost:
            refund_amount = self.estimated_cost - self.final_cost
            
            from django.db.models import F
            user = self.vehicle.user
            wallet_tx = user.adjust_wallet_balance(
                refund_amount,
                transaction_type='refund',
                description=f'Refund for early session end at {self.zone.name}',
                parking_session=self
            )

            wallet_tx.metadata.update({
                'session_id': str(self.id),
                'estimated_cost': str(self.estimated_cost),
                'final_cost': str(self.final_cost),
            })
            wallet_tx.save(update_fields=['metadata'])
            
            notify_wallet_refund(wallet_tx, self)
        elif self.final_cost > self.estimated_cost:
            overdue_charge = self.final_cost - self.estimated_cost
            user = self.vehicle.user
            
            wallet_tx = user.adjust_wallet_balance(
                -overdue_charge,
                transaction_type='payment',
                description=f'Overdue parking charge for {self.zone.name}',
                parking_session=self
            )
            
            if user.wallet_balance < 0:
                from apps.enforcement.models import Violation
                from apps.common.constants import ViolationType
                from apps.notifications.notification_triggers import notify_violation_issued
                
                violation = Violation.objects.create(
                    vehicle=self.vehicle,
                    officer=None, 
                    zone=self.zone,
                    parking_session=self,
                    violation_type=ViolationType.OVERDUE_PARKING,
                    description=f'Vehicle parked beyond planned end time. Overdue charge: {overdue_charge}',
                    fine_amount=overdue_charge,
                    latitude=self.zone.latitude,
                    longitude=self.zone.longitude
                )
                
                v_message = f"An overdue parking violation has been issued at {self.zone.name}. Fine: {overdue_charge}. Your wallet balance is {user.wallet_balance}"
                notify_violation_issued(violation, message=v_message)

        self.status = ParkingStatus.COMPLETED
        

        if getattr(self.zone, 'zone_type', 'company') == 'private' and self.zone.owner:
            owner = self.zone.owner
            commission_amount = (self.final_cost * (self.zone.commission_rate / Decimal('100.0'))).quantize(Decimal('0.01'))
            owner_earnings = self.final_cost - commission_amount
            
            if owner_earnings > 0:
                owner.adjust_wallet_balance(
                    owner_earnings, 
                    country=self.zone.country,
                    transaction_type='earning',
                    description=f'Earnings from parking session {self.id} at {self.zone.name}',
                    parking_session=self
                )
                

        try:
            from apps.rewards.tasks import award_loyalty_points_task
            award_loyalty_points_task.delay(
                user_id=str(self.vehicle.user.id),
                amount_spent=float(self.final_cost),
                description=f"Parking at {self.zone.name}",
                reference_id=str(self.id)
            )
        except Exception as e:
            print(f"Error scheduling point awarding: {e}")

        if self.parking_slot:
            self.parking_slot.status = SlotStatus.AVAILABLE
            self.parking_slot.save()
        
        self.save()

        from apps.notifications.notification_triggers import notify_parking_ended, notify_officers_session_event
        notify_parking_ended(self)
        notify_officers_session_event(self, 'session_ended')
        
        return True

    def cancel_session(self):
        """Cancel an active session and calculate refund"""
        if self.status != ParkingStatus.ACTIVE:
            raise ValidationError(_("Only active sessions can be cancelled"))
            
        now = timezone.now()
        if now >= self.planned_end_time:
            self.end_session()
            return 0
            
        total_planned_seconds = (self.planned_end_time - self.start_time).total_seconds()
        remaining_seconds = (self.planned_end_time - now).total_seconds()
        refund_amount = (Decimal(str(remaining_seconds)) / Decimal(str(total_planned_seconds))) * self.estimated_cost
        refund_amount = refund_amount.quantize(Decimal('0.01'))
        
        self.actual_end_time = now
        self.final_cost = self.estimated_cost - refund_amount
        self.status = ParkingStatus.CANCELLED
        
        if self.parking_slot:
            self.parking_slot.status = SlotStatus.AVAILABLE
            self.parking_slot.save()
            
        self.save()
        
        if refund_amount > 0:
            user = self.vehicle.user
            wallet_tx = user.adjust_wallet_balance(
                refund_amount,
                transaction_type='refund',
                description=f"Refund for cancelled session at {self.zone.name}",
                parking_session=self
            )
            
            from apps.notifications.notification_triggers import notify_wallet_refund
            notify_wallet_refund(wallet_tx, self)
            
        return refund_amount

    @property
    def qr_code_data(self):
        """Generate a detailed verification string for QR code"""
        from apps.common.utils import get_user_local_time
        driver = self.vehicle.user
        local_start = get_user_local_time(driver, self.start_time)
        local_expiry = get_user_local_time(driver, self.planned_end_time)
        
        start = local_start.strftime("%Y-%m-%d %H:%M")
        expiry = local_expiry.strftime("%Y-%m-%d %H:%M")
        
        data = [
            "SPACE VERIFIED PASS",
            f"ID: {self.id}",
            f"Driver: {driver.full_name}",
            f"Phone: {driver.phone}",
            f"Vehicle: {self.vehicle.license_plate}",
            f"Zone: {self.zone.name}",
            f"Started: {start}",
            f"Expires: {expiry}",
            f"Status: {self.status.upper()}",
        ]
        return "\r\n".join(data)

class ParkingCommand(BaseModel):
    ACTION_CHOICES = [
        ('start', _('Start')),
        ('extend', _('Extend')),
        ('stop', _('Stop')),
    ]

    user = models.ForeignKey('accounts.User', on_delete=models.CASCADE, related_name='parking_commands')
    idempotency_key = models.CharField(max_length=100)
    action = models.CharField(max_length=10, choices=ACTION_CHOICES)
    request_fingerprint = models.CharField(max_length=64)
    parking_session = models.ForeignKey(
        ParkingSession,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='commands',
    )
    response_status = models.PositiveSmallIntegerField(default=200)
    response_data = models.JSONField(default=dict, blank=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=['user', 'idempotency_key'],
                name='prk_cmd_user_key_uniq',
            ),
        ]

    def __str__(self):
        return f'{self.action} - {self.idempotency_key}'

class Reservation(RegionalModel, BaseModel):
    STATUS_CHOICES = [
        ('pending_payment', _('Pending Payment')),
        ('confirmed', _('Confirmed')),
        ('cancelled', _('Cancelled')),
        ('completed', _('Completed')),
        ('expired', _('Expired')),
    ]

    vehicle = models.ForeignKey('accounts.Vehicle', on_delete=models.CASCADE, related_name='reservations')
    zone = models.ForeignKey(Zone, on_delete=models.CASCADE, related_name='reservations')
    parking_slot = models.ForeignKey(ParkingSlot, on_delete=models.SET_NULL, null=True, blank=True)
    reserved_from = models.DateTimeField(db_index=True)
    reserved_until = models.DateTimeField(db_index=True)
    cost = models.DecimalField(max_digits=12, decimal_places=2)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='pending_payment', db_index=True)
    payment_reference = models.CharField(max_length=100, blank=True, null=True, help_text=_("Payment transaction reference"))
    service_fee = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal('0.00'), help_text=_("Non-refundable service fee (5%)"))
    is_active = models.BooleanField(default=True)

    class Meta:
        indexes = [
            models.Index(fields=['zone', 'status', 'reserved_from', 'reserved_until']),
            models.Index(fields=['vehicle', 'status']),
            models.Index(fields=['reserved_from'], name='prk_res_from_idx'),
            models.Index(fields=['reserved_until'], name='prk_res_until_idx'),
            models.Index(fields=['created_at'], name='prk_res_created_idx'),
        ]

    def __str__(self):
        return f"{self.vehicle.license_plate} - {self.zone.name} ({self.status})"

    def save(self, *args, **kwargs):
        if self.zone and not self.country:
            self.country = self.zone.country
            
        if self.status in ['cancelled', 'expired', 'completed']:
            if self.parking_slot and self.parking_slot.status != SlotStatus.AVAILABLE:
                self.parking_slot.status = SlotStatus.AVAILABLE
                self.parking_slot.save(update_fields=['status'])
        super().save(*args, **kwargs)

class ApplicationStatus(models.TextChoices):
    PENDING = 'pending', _('Pending')
    APPROVED = 'approved', _('Approved')
    REJECTED = 'rejected', _('Rejected')

class ZoneApplication(RegionalModel, BaseModel):
    user = models.ForeignKey('accounts.User', on_delete=models.CASCADE, related_name='zone_applications')
    proposed_name = models.CharField(max_length=100)
    address = models.TextField()
    latitude = models.DecimalField(max_digits=9, decimal_places=6)
    longitude = models.DecimalField(max_digits=9, decimal_places=6)
    total_slots = models.IntegerField(default=1)
    proposed_hourly_rate = models.DecimalField(max_digits=12, decimal_places=2)
    operating_hours = models.CharField(max_length=100, default="24/7", help_text=_("E.g., 24/7, 8 AM - 6 PM, Weekends only"))
    parking_surface = models.CharField(max_length=50, choices=[
        ('paved', _('Paved/Concrete')),
        ('gravel', _('Gravel/Dirt')),
        ('indoor', _('Indoor/Garage')),
    ], default='paved')
    has_security = models.BooleanField(default=False, help_text=_("Is there a physical security guard?"))
    has_cctv = models.BooleanField(default=False, help_text=_("Are there CCTV cameras covering the area?"))
    access_instructions = models.TextField(blank=True, help_text=_("Specific directions on how to find or enter the space"))
    status = models.CharField(max_length=20, choices=ApplicationStatus.choices, default=ApplicationStatus.PENDING)
    documents = models.FileField(upload_to='zone_applications/docs/', null=True, blank=True, help_text=_("Proof of ownership or ID"))
    zone_picture = models.ImageField(upload_to='zone_applications/pics/', null=True, blank=True, help_text=_("Photo of the actual parking zone"))
    admin_notes = models.TextField(blank=True, help_text=_("Internal notes by admins"))
    created_zone = models.ForeignKey(Zone, on_delete=models.SET_NULL, null=True, blank=True, related_name='application')

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.proposed_name} ({self.get_status_display()})"