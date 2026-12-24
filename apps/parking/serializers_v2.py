from datetime import timedelta
from decimal import Decimal

from rest_framework import serializers
from .models import Zone, ParkingSlot, ParkingSession, Reservation, ZoneApplication, PricingRule, TimeBasedPricingRule, DemandBasedPricingRule, SpecialEventPricingRule

class ParkingSlotSerializer(serializers.ModelSerializer):
    class Meta:
        model = ParkingSlot
        fields = ['id', 'slot_code', 'status', 'slot_type', 'diagram_x', 'diagram_y', 
                  'diagram_width', 'diagram_height', 'diagram_rotation']

class ZoneDetailSerializer(serializers.ModelSerializer):
    available_slots = serializers.SerializerMethodField()
    occupied_slots = serializers.SerializerMethodField()
    occupancy_rate = serializers.SerializerMethodField()
    capacity = serializers.SerializerMethodField()
    currency = serializers.SerializerMethodField()
    currency_symbol = serializers.SerializerMethodField()
    slots = ParkingSlotSerializer(many=True, read_only=True)
    
    class Meta:
        model = Zone
        fields = ['id', 'name', 'code', 'description', 'hourly_rate', 'max_duration_hours',
                  'total_slots', 'capacity', 'available_slots', 'occupied_slots', 'occupancy_rate',
                  'latitude', 'longitude', 'radius_meters', 'zone_image', 'diagram_image',
                  'diagram_width', 'diagram_height', 'slots', 'created_at',
                  'zone_type', 'supports_reservations', 'supports_anpr', 'supports_ev',
                  'operator_name', 'map_polygon', 'currency', 'currency_symbol']
    
    def get_available_slots(self, obj):
        return getattr(obj, 'annotated_available_slots', obj.available_slots)
    
    def get_occupied_slots(self, obj):
        return getattr(obj, 'annotated_active_sessions', obj.occupied_slots)
    
    def get_capacity(self, obj):
        return getattr(obj, 'annotated_capacity', obj.capacity)
    
    def get_currency(self, obj):
        return obj.country.currency if obj.country_id and obj.country else 'UGX'

    def get_currency_symbol(self, obj):
        return obj.country.currency_symbol if obj.country_id and obj.country else 'UGX'

    def get_occupancy_rate(self, obj):
        capacity = getattr(obj, 'annotated_capacity', obj.capacity)
        occupied = getattr(obj, 'annotated_active_sessions', obj.occupied_slots)
        if capacity == 0:
            return 0
        return round((occupied / capacity) * 100, 2)

class ZoneListSerializer(serializers.ModelSerializer):
    available_slots = serializers.SerializerMethodField()
    occupied_slots = serializers.SerializerMethodField()
    occupancy_rate = serializers.SerializerMethodField()
    capacity = serializers.SerializerMethodField()
    distance = serializers.SerializerMethodField()
    currency = serializers.SerializerMethodField()
    currency_symbol = serializers.SerializerMethodField()
    
    class Meta:
        model = Zone
        fields = ['id', 'name', 'code', 'description', 'hourly_rate', 'max_duration_hours',
                  'total_slots', 'capacity', 'available_slots', 'occupied_slots', 'occupancy_rate', 'latitude', 
                  'longitude', 'radius_meters', 'zone_image', 'distance', 'created_at',
                  'zone_type', 'supports_reservations', 'supports_anpr', 'supports_ev',
                  'operator_name', 'map_polygon', 'currency', 'currency_symbol']
    
    def get_available_slots(self, obj):
        return getattr(obj, 'annotated_available_slots', obj.available_slots)
    
    def get_occupied_slots(self, obj):
        return getattr(obj, 'annotated_active_sessions', obj.occupied_slots)
    
    def get_capacity(self, obj):
        return getattr(obj, 'annotated_capacity', obj.capacity)
    
    def get_currency(self, obj):
        return obj.country.currency if obj.country_id and obj.country else 'UGX'

    def get_currency_symbol(self, obj):
        return obj.country.currency_symbol if obj.country_id and obj.country else 'UGX'

    def get_occupancy_rate(self, obj):
        capacity = getattr(obj, 'annotated_capacity', obj.capacity)
        occupied = getattr(obj, 'annotated_active_sessions', obj.occupied_slots)
        if capacity == 0:
            return 0
        return round((occupied / capacity) * 100, 2)
    
    def get_distance(self, obj):
        return getattr(obj, 'distance', None)

class ParkingSessionSerializer(serializers.ModelSerializer):
    zone_name = serializers.CharField(source='zone.name', read_only=True)
    hourly_rate = serializers.SerializerMethodField()
    max_duration_hours = serializers.IntegerField(source='zone.max_duration_hours', read_only=True)
    currency = serializers.SerializerMethodField()
    currency_symbol = serializers.SerializerMethodField()
    vehicle_plate = serializers.CharField(source='vehicle.license_plate', read_only=True)
    vehicle_id = serializers.UUIDField(source='vehicle.id', read_only=True)
    zone_id = serializers.UUIDField(source='zone.id', read_only=True)
    slot_code = serializers.CharField(source='parking_slot.slot_code', read_only=True)
    slot_type = serializers.CharField(source='parking_slot.slot_type', read_only=True)
    duration_minutes = serializers.ReadOnlyField()
    note = serializers.CharField(source='user_note', read_only=True)
    
    class Meta:
        model = ParkingSession
        fields = ['id', 'vehicle_id', 'zone_id', 'vehicle_plate', 'zone_name', 'hourly_rate',
                  'slot_code', 'slot_type', 'profile_type', 'note',
                  'start_time', 'planned_end_time', 'actual_end_time', 'duration_minutes',
                  'status', 'is_overdue', 'estimated_cost', 'final_cost', 'qr_code_data',
                  'can_extend', 'auto_extend_enabled', 'created_at', 'currency', 'currency_symbol',
                  'max_duration_hours']
        read_only_fields = ['id', 'start_time', 'created_at', 'can_extend']

    def get_hourly_rate(self, obj):
        return obj.zone.get_current_hourly_rate(obj.start_time)

    def get_currency(self, obj):
        return obj.zone.country.currency if obj.zone.country_id and obj.zone.country else 'UGX'

    def get_currency_symbol(self, obj):
        return obj.zone.country.currency_symbol if obj.zone.country_id and obj.zone.country else 'UGX'

class StartParkingSerializer(serializers.Serializer):
    vehicle_id = serializers.UUIDField()
    zone_id = serializers.UUIDField()
    slot_id = serializers.UUIDField(required=False, allow_null=True)
    duration_hours = serializers.DecimalField(max_digits=10, decimal_places=5, default=1, min_value=0.25, max_value=24)
    payment_method = serializers.ChoiceField(choices=['wallet', 'pesapal'], default='wallet')
    profile_type = serializers.ChoiceField(choices=['private', 'business'], default='private')
    idempotency_key = serializers.CharField(max_length=100, required=False, allow_blank=False)

class EndParkingSerializer(serializers.Serializer):
    session_id = serializers.UUIDField()
    idempotency_key = serializers.CharField(max_length=100, required=False, allow_blank=False)

class ExtendParkingSerializer(serializers.Serializer):
    session_id = serializers.UUIDField()
    idempotency_key = serializers.CharField(max_length=100, required=False, allow_blank=False)
    additional_hours = serializers.DecimalField(
        max_digits=5,
        decimal_places=2,
        min_value=Decimal('0.25'),
        max_value=Decimal('24'),
        default=Decimal('1'),
    )

class ReservationSerializer(serializers.ModelSerializer):
    zone_name = serializers.CharField(source='zone.name', read_only=True)
    vehicle_plate = serializers.CharField(source='vehicle.license_plate', read_only=True)
    start_time = serializers.DateTimeField(source='reserved_from', read_only=True)
    end_time = serializers.DateTimeField(source='reserved_until', read_only=True)
    currency = serializers.SerializerMethodField()
    currency_symbol = serializers.SerializerMethodField()
    
    class Meta:
        model = Reservation
        fields = ['id', 'vehicle_plate', 'zone_name', 'start_time', 'end_time', 
                  'status', 'cost', 'payment_reference', 'created_at', 'currency', 'currency_symbol']
        read_only_fields = ['id', 'created_at', 'status', 'cost', 'payment_reference']

    def get_currency(self, obj):
        return obj.zone.country.currency if obj.zone.country_id and obj.zone.country else 'UGX'

    def get_currency_symbol(self, obj):
        return obj.zone.country.currency_symbol if obj.zone.country_id and obj.zone.country else 'UGX'

class CreateReservationSerializer(serializers.Serializer):
    vehicle_id = serializers.UUIDField()
    zone_id = serializers.UUIDField()
    start_time = serializers.DateTimeField(required=False)
    end_time = serializers.DateTimeField(required=False)
    reserved_from = serializers.DateTimeField(required=False)
    reserved_until = serializers.DateTimeField(required=False)
    confirm_immediately = serializers.BooleanField(default=False)
    payment_method = serializers.ChoiceField(choices=['wallet', 'pesapal'], default='wallet')
    created_at = serializers.DateTimeField(read_only=True)

    def validate(self, data):
        """Ensure either start_time/end_time OR reserved_from/reserved_until are provided"""
        start = data.get('start_time') or data.get('reserved_from')
        end = data.get('end_time') or data.get('reserved_until')
        
        if not start:
             raise serializers.ValidationError("Start time (reserved_from) is required")
        if not end:
             raise serializers.ValidationError("End time (reserved_until) is required")
             
        if end <= start:
            raise serializers.ValidationError(
                {'reserved_until': "Reservation end time must be after its start time."}
            )
        if end - start < timedelta(minutes=15):
            raise serializers.ValidationError(
                {'reserved_until': "Reservations must be at least 15 minutes long."}
            )
        return data


class ZoneSerializer(serializers.ModelSerializer):
    """Simple zone serializer for officer app"""
    active_sessions = serializers.SerializerMethodField()
    slots = ParkingSlotSerializer(many=True, read_only=True)
    
    class Meta:
        model = Zone
        fields = [
            'id', 'name', 'code', 'total_slots', 'occupied_slots',
            'available_slots', 'active_sessions', 'latitude', 'longitude',
            'operator_name', 'supports_anpr', 'supports_ev',
            'radius_meters', 'diagram_width', 'diagram_height', 'slots',
        ]
    
    def get_active_sessions(self, obj):
        """Get count of active sessions in this zone"""
        from apps.common.constants import ParkingStatus
        return obj.sessions.filter(status=ParkingStatus.ACTIVE).count()


class ParkingSessionDetailSerializer(serializers.ModelSerializer):
    """Detailed parking session serializer for officer app"""
    vehicle_plate = serializers.CharField(source='vehicle.license_plate', read_only=True)
    driver_name = serializers.SerializerMethodField()
    driver_phone = serializers.CharField(source='vehicle.user.phone', read_only=True)
    zone_name = serializers.CharField(source='zone.name', read_only=True)
    slot_number = serializers.CharField(source='parking_slot.slot_code', read_only=True)
    
    class Meta:
        model = ParkingSession
        fields = ['id', 'vehicle_plate', 'driver_name', 'driver_phone', 'zone_name',
                  'slot_number', 'start_time', 'planned_end_time', 'actual_end_time',
                  'status', 'is_overdue', 'estimated_cost', 'final_cost', 'created_at']
    
    def get_driver_name(self, obj):
        """Get driver's full name"""
        user = obj.vehicle.user
        return f"{user.first_name} {user.last_name}".strip() or user.email

class ZoneApplicationSerializer(serializers.ModelSerializer):
    class Meta:
        model = ZoneApplication
        fields = ('id', 'proposed_name', 'address', 'latitude', 'longitude', 
                 'total_slots', 'proposed_hourly_rate', 'operating_hours', 
                 'parking_surface', 'has_security', 'has_cctv', 'access_instructions',
                 'status', 'documents', 'created_at')
        read_only_fields = ('id', 'status', 'created_at')

class OwnerZoneSerializer(serializers.ModelSerializer):
    available_slots_count = serializers.ReadOnlyField()
    active_sessions_count = serializers.ReadOnlyField()
    
    class Meta:
        model = Zone
        fields = ('id', 'name', 'code', 'description', 'hourly_rate', 'max_duration_hours', 
                 'total_slots', 'is_active', 'latitude', 'longitude', 'commission_rate',
                 'available_slots_count', 'active_sessions_count')
        read_only_fields = ('id', 'commission_rate', 'active_sessions_count', 'available_slots_count')

class ZoneEditSerializer(serializers.ModelSerializer):
    """Comprehensive zone editing serializer for zone owners"""
    current_occupancy_rate = serializers.ReadOnlyField()
    active_pricing_rules_count = serializers.SerializerMethodField()
    
    class Meta:
        model = Zone
        fields = ('id', 'name', 'code', 'description', 'hourly_rate', 'max_duration_hours',
                 'total_slots', 'is_active', 'supports_dynamic_pricing', 'supports_reservations',
                 'latitude', 'longitude', 'radius_meters', 'zone_image', 'diagram_image',
                 'diagram_width', 'diagram_height', 'commission_rate', 'current_occupancy_rate',
                 'active_pricing_rules_count')
        read_only_fields = ('id', 'commission_rate', 'current_occupancy_rate', 'active_pricing_rules_count')
    
    def get_active_pricing_rules_count(self, obj):
        return obj.pricing_rules.filter(is_active=True).count()

class PricingRuleSerializer(serializers.ModelSerializer):
    """Base serializer for pricing rules"""
    class Meta:
        model = PricingRule
        fields = ('id', 'rule_type', 'name', 'description', 'hourly_rate', 'is_active', 'priority', 'created_at')
        read_only_fields = ('id', 'created_at')

class TimeBasedPricingRuleSerializer(PricingRuleSerializer):
    """Serializer for time-based pricing rules"""
    class Meta(PricingRuleSerializer.Meta):
        model = TimeBasedPricingRule
        fields = PricingRuleSerializer.Meta.fields + ('start_time', 'end_time', 'days_of_week')

class DemandBasedPricingRuleSerializer(PricingRuleSerializer):
    """Serializer for demand-based pricing rules"""
    class Meta(PricingRuleSerializer.Meta):
        model = DemandBasedPricingRule
        fields = PricingRuleSerializer.Meta.fields + ('occupancy_threshold', 'comparison')

class SpecialEventPricingRuleSerializer(PricingRuleSerializer):
    """Serializer for special event pricing rules"""
    class Meta(PricingRuleSerializer.Meta):
        model = SpecialEventPricingRule
        fields = PricingRuleSerializer.Meta.fields + ('start_datetime', 'end_datetime')
