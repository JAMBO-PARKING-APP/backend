"""
Parking App API Endpoints for User App
- Zone listing and search
- Parking session management
- Reservations
- Real-time availability
"""

from datetime import timedelta
import logging
from django.contrib.auth import get_user_model
from django.core.mail import send_mail
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.db import transaction
from decimal import Decimal
from django.db.models import Q
from rest_framework import status, generics
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from django.core.cache import caches
from apps.common.constants import ParkingStatus, SlotStatus
from .models import Zone, ParkingSlot, ParkingSession, Reservation, ZoneApplication, PricingRule
from .serializers_v2 import (
    ZoneListSerializer, ZoneDetailSerializer, ParkingSessionSerializer,
    ReservationSerializer, StartParkingSerializer, EndParkingSerializer,
    ExtendParkingSerializer,
    CreateReservationSerializer, ZoneApplicationSerializer, OwnerZoneSerializer,
    PricingRuleSerializer, TimeBasedPricingRuleSerializer, DemandBasedPricingRuleSerializer,
    SpecialEventPricingRuleSerializer, ZoneEditSerializer
)
from apps.parking.services.idempotency import (
    command_request,
    record_command,
    replay_command,
)

class ZoneApplicationCreateAPIView(generics.CreateAPIView):
    """Submit a new application to become a zone owner"""
    queryset = ZoneApplication.objects.all()
    serializer_class = ZoneApplicationSerializer
    permission_classes = [IsAuthenticated]

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)

class OwnerZoneListAPIView(generics.ListAPIView):
    """List zones owned by the current user"""
    serializer_class = OwnerZoneSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Zone.objects.filter(owner=self.request.user, is_active=True)

class OwnerZoneUpdateAPIView(generics.RetrieveUpdateAPIView):
    """Retrieve or update zone details for the current owner"""
    serializer_class = OwnerZoneSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Zone.objects.filter(owner=self.request.user, is_active=True)
from apps.payments.models import WalletTransaction

class ZoneListAPIView(generics.ListAPIView):
    """List all active parking zones"""
    queryset = Zone.objects.filter(is_active=True)
    serializer_class = ZoneListSerializer
    permission_classes = [IsAuthenticated]
    
class ZoneListAPIView(generics.ListAPIView):
    """List all active parking zones"""
    queryset = Zone.objects.filter(is_active=True)
    serializer_class = ZoneListSerializer
    permission_classes = [IsAuthenticated]
    
    def list(self, request, *args, **kwargs):
        from apps.common.utils import calculate_distance
        search = request.query_params.get('search')
        available_only = request.query_params.get('available_only', 'false').lower() == 'true'
        lat = request.query_params.get('lat')
        lng = request.query_params.get('lng')
        
        if not search:
            from apps.common.models import get_current_country
            cache = caches['default']
            country = get_current_country()
            country_id = str(country.id) if country else 'global'
            is_staff = request.user.is_staff
            cache_key = f"zone_list_v3_country_{country_id}_staff_{is_staff}_{available_only}_lat_{lat}_lng_{lng}"
            cached_data = cache.get(cache_key)
            if cached_data:
                return Response(cached_data)

        queryset = self.get_queryset()
        
        if lat and lng:
            zones = list(queryset)
            for zone in zones:
                zone.distance = calculate_distance(float(lat), float(lng), zone.latitude, zone.longitude)
            zones.sort(key=lambda z: z.distance)
            queryset = zones
        
        page = self.paginate_queryset(queryset)
        if page is not None:
            serializer = self.get_serializer(page, many=True)
            data = serializer.data
            if not search:
                cache.set(cache_key, data, timeout=300) 
            return self.get_paginated_response(data)

        serializer = self.get_serializer(queryset, many=True)
        return Response(serializer.data)

    def get_queryset(self):
        from django.db.models import Count, Q, Case, When, F, Value
        
        now = timezone.now()
        queryset = Zone.objects.filter(is_active=True).annotate(
            annotated_active_sessions=Count(
                'sessions', 
                filter=Q(sessions__status=ParkingStatus.ACTIVE),
                distinct=True
            ),
            annotated_confirmed_reservations=Count(
                'reservations',
                filter=Q(
                    reservations__status='confirmed',
                    reservations__reserved_from__lte=now,
                    reservations__reserved_until__gt=now
                ),
                distinct=True
            ),
            annotated_capacity=Case(
                When(total_slots__gt=0, then=F('total_slots')),
                default=Count('slots', distinct=True),
            )
        ).annotate(
            annotated_available_slots=Case(
                When(annotated_capacity__gt=(F('annotated_active_sessions') + F('annotated_confirmed_reservations')), 
                     then=F('annotated_capacity') - (F('annotated_active_sessions') + F('annotated_confirmed_reservations'))),
                default=Value(0),
            )
        ).select_related('country')
        
        
        search = self.request.query_params.get('search')
        if search:
            queryset = queryset.filter(Q(name__icontains=search) | Q(description__icontains=search))
        
        available_only = self.request.query_params.get('available_only', 'false').lower() == 'true'
        if available_only:
            queryset = queryset.filter(annotated_available_slots__gt=0)
        
        return queryset

class ZoneDetailAPIView(generics.RetrieveAPIView):
    """Get detailed information about a specific zone"""
    queryset = Zone.objects.filter(is_active=True).select_related('country').prefetch_related('slots')
    serializer_class = ZoneDetailSerializer
    permission_classes = [IsAuthenticated]
    lookup_field = 'pk'

    def retrieve(self, request, *args, **kwargs):
        cache = caches['default']
        zone_id = kwargs.get(self.lookup_field)
        cache_key = f"zone_detail_{zone_id}"
        cached_data = cache.get(cache_key)
        if cached_data is not None:
            return Response(cached_data)

        response = super().retrieve(request, *args, **kwargs)
        if response.status_code == status.HTTP_200_OK:
            cache.set(cache_key, response.data, timeout=60)
        return response

class ZoneAvailabilityAPIView(APIView):
    """Get real-time availability information for a zone"""
    permission_classes = [IsAuthenticated]
    
    def get(self, request, zone_id):
        cache = caches['default']
        cache_key = f"zone_availability_{zone_id}"
        cached_data = cache.get(cache_key)
        if cached_data is not None:
            return Response(cached_data)

        try:
            zone = Zone.objects.get(id=zone_id, is_active=True)
            available_slots = zone.available_slots_count
            occupied_slots = zone.occupied_slots
            reserved_slots = zone.slots.filter(status=SlotStatus.RESERVED).count()
            disabled_slots = zone.slots.filter(status=SlotStatus.DISABLED).count()
            total_slots = zone.capacity
            
            data = {
                'zone_id': zone.id,
                'zone_name': zone.name,
                'available_slots': available_slots,
                'occupied_slots': occupied_slots,
                'reserved_slots': reserved_slots,
                'disabled_slots': disabled_slots,
                'total_slots': total_slots,
                'capacity': total_slots,
                'occupancy_rate': round(zone.occupancy_rate, 2),
                'hourly_rate': float(zone.hourly_rate),
                'latitude': float(zone.latitude),
                'longitude': float(zone.longitude),
                'radius_meters': zone.radius_meters
            }
            cache.set(cache_key, data, timeout=10)
            return Response(data, status=status.HTTP_200_OK)
        except Zone.DoesNotExist:
            return Response({
                'error': 'Zone not found'
            }, status=status.HTTP_404_NOT_FOUND)

class StartParkingAPIView(APIView):
    """Start a parking session"""
    permission_classes = [IsAuthenticated]
    
    @transaction.atomic
    def post(self, request):
        serializer = StartParkingSerializer(data=request.data)
        if not serializer.is_valid():
            logger = logging.getLogger(__name__)
            logger.error(f"StartParkingAPIView: Serializer validation failed: {serializer.errors}. Data: {request.data}")
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

        command_request_data = command_request(request, 'start')
        if command_request_data is not None:
            get_user_model().objects.select_for_update().get(pk=request.user.pk)
            replay = replay_command(request.user, command_request_data)
            if replay is not None:
                return replay
        
        try:
            vehicle = request.user.vehicles.get(id=serializer.validated_data['vehicle_id'], is_active=True)
            zone_id = serializer.validated_data['zone_id']
            try:
                zone = Zone.objects.get(id=zone_id, is_active=True)
            except Zone.DoesNotExist:
                logger = logging.getLogger(__name__)
                zone_exists = Zone.all_objects.filter(
                    id=zone_id,
                    is_active=True,
                ).exists()
                logger.warning(
                    'Parking start rejected for unavailable zone %s (exists outside current country: %s)',
                    zone_id,
                    zone_exists,
                )
                return Response(
                    {
                        'error': (
                            'The selected parking zone is no longer available '
                            'in your current country. Refresh the zone list and '
                            'select an available zone.'
                        )
                    },
                    status=status.HTTP_404_NOT_FOUND,
                )
            duration_hours = float(serializer.validated_data.get('duration_hours', 1))
            logger = logging.getLogger(__name__)
            if duration_hours > zone.max_duration_hours:
                return Response(
                    {
                        'error': (
                            f'The maximum parking duration in this zone is '
                            f'{zone.max_duration_hours} hours.'
                        )
                    },
                    status=status.HTTP_400_BAD_REQUEST,
                )
            
            active_session = ParkingSession.objects.filter(
                vehicle=vehicle,
                status=ParkingStatus.ACTIVE
            ).first()
            
            if active_session and active_session.planned_end_time and timezone.now() > active_session.planned_end_time:
                logger.info(f"Self-healing: Ending overdue session {active_session.id} for vehicle {vehicle.license_plate}")
                active_session.end_session()
                active_session = None
            
            if active_session:
                return Response({
                    'error': 'Vehicle already has an active parking session',
                    'session': ParkingSessionSerializer(active_session).data
                }, status=status.HTTP_400_BAD_REQUEST)
            
            parking_slot = None
            slot_id = serializer.validated_data.get('slot_id')
            session_start = timezone.now()
            planned_end = session_start + timedelta(hours=duration_hours)
            can_extend = True
            
            if slot_id:
                try:
                    parking_slot = ParkingSlot.objects.select_for_update().get(
                        id=slot_id,
                        zone=zone,
                        status=SlotStatus.AVAILABLE
                    )
                    upcoming_res = Reservation.objects.filter(
                        parking_slot=parking_slot,
                        status__in=['confirmed', 'pending_payment'],
                        reserved_from__gt=timezone.now()
                    ).order_by('reserved_from').first()

                    if upcoming_res:
                        if planned_end >= upcoming_res.reserved_from:
                            return Response({
                                'error': 'Selected slot is reserved in the future and overlaps with your requested duration.'
                            }, status=status.HTTP_400_BAD_REQUEST)
                        else:
                            can_extend = False
                            
                except ParkingSlot.DoesNotExist:
                    return Response({
                        'error': 'Selected parking slot is not available'
                    }, status=status.HTTP_400_BAD_REQUEST)
            else:
                available_slots = zone.slots.select_for_update().filter(status=SlotStatus.AVAILABLE)
                if not available_slots:
                    return Response({
                        'error': 'No available slots in this zone'
                    }, status=status.HTTP_400_BAD_REQUEST)

                from django.db.models import Exists, OuterRef
                slots_without_res = available_slots.filter(
                    ~Exists(
                        Reservation.objects.filter(
                            parking_slot=OuterRef('pk'),
                            status__in=['confirmed', 'pending_payment'],
                            reserved_from__gt=timezone.now()
                        )
                    )
                )

                parking_slot = slots_without_res.first()

                if not parking_slot:
                    for slot in available_slots:
                        next_res = Reservation.objects.filter(
                            parking_slot=slot,
                            status__in=['confirmed', 'pending_payment'],
                            reserved_from__gt=timezone.now()
                        ).order_by('reserved_from').first()

                        if next_res and planned_end < next_res.reserved_from:
                            parking_slot = slot
                            can_extend = False
                            break
                    
                    if not parking_slot:
                        return Response({
                            'error': 'All available slots have upcoming reservations that overlap with your duration. Please try a shorter duration.'
                        }, status=status.HTTP_400_BAD_REQUEST)

            hourly_rate = zone.get_current_hourly_rate(session_start)
            estimated_cost = (
                hourly_rate * Decimal(str(duration_hours))
            ).quantize(Decimal('0.01'))
            logger.debug("Starting parking: user=%s vehicle=%s zone=%s duration_hours=%s planned_end=%s estimated_cost=%s",
                         request.user.id, vehicle.id, zone.id, duration_hours, planned_end.isoformat(), str(estimated_cost))
            
            payment_method = serializer.validated_data.get('payment_method', 'wallet')
            
            if payment_method == 'wallet':
                if request.user.wallet_balance < estimated_cost:
                    return Response({
                        'error': f'Insufficient wallet balance. Required: {estimated_cost}, Available: {request.user.wallet_balance}'
                    }, status=status.HTTP_400_BAD_REQUEST)
    
                with transaction.atomic():
                    wallet_tx = request.user.adjust_wallet_balance(
                        -estimated_cost,
                        transaction_type='payment',
                        description=f'Parking payment for zone {zone.name}'
                    )
                    
                    parking_slot.status = SlotStatus.OCCUPIED
                    parking_slot.save()
                    session = ParkingSession.objects.create(
                        vehicle=vehicle,
                        zone=zone,
                        parking_slot=parking_slot,
                        start_time=session_start,
                        planned_end_time=planned_end,
                        estimated_cost=estimated_cost,
                        status=ParkingStatus.ACTIVE,
                        can_extend=can_extend,
                        profile_type=serializer.validated_data['profile_type'],
                    )
                    
                    from apps.notifications.notification_triggers import notify_payment_success, notify_parking_started
                    notify_payment_success(wallet_tx)
                    notify_parking_started(session)
                
                response_data = {
                    'message': 'Parking session started successfully',
                    'session': ParkingSessionSerializer(session).data
                }
                record_command(
                    request.user,
                    command_request_data,
                    response_data,
                    status.HTTP_201_CREATED,
                    parking_session=session,
                )
                return Response(response_data, status=status.HTTP_201_CREATED)

            elif payment_method == 'pesapal':
                from apps.payments.pesapal_service import PesapalService
                from apps.payments.models import Transaction as PaymentTransaction
                import uuid
                
                merchant_reference = str(uuid.uuid4())
                country = getattr(request.user, 'country', None)
                pesapal = PesapalService(config_obj=PesapalService.get_config_for_country(country))
                processor_response = {
                    'parking_intent': {
                        'vehicle_id': str(vehicle.id),
                        'zone_id': str(zone.id),
                        'slot_id': str(parking_slot.id) if parking_slot else None,
                        'duration_hours': float(duration_hours),
                        'amount': str(estimated_cost),
                        'profile_type': serializer.validated_data['profile_type'],
                        'idempotency_key': (
                            command_request_data[0]
                            if command_request_data is not None
                            else None
                        ),
                    }
                }
                
                trans = PaymentTransaction.objects.create(
                    user=request.user,
                    amount=estimated_cost,
                    idempotency_key=merchant_reference,
                    pesapal_merchant_reference=merchant_reference,
                    status='pending',
                    processor_response=processor_response
                )
                
                payment_response = pesapal.create_payment(
                    amount=estimated_cost,
                    merchant_reference=merchant_reference,
                    description=f"Parking at {zone.name}",
                    user=request.user,
                    currency=country.currency if country else "UGX"
                )
                
                if not payment_response or 'order_tracking_id' not in payment_response:
                    trans.status = 'failed'
                    trans.save()
                    return Response({'error': 'Failed to initiate payment gateway'}, status=status.HTTP_400_BAD_REQUEST)
                
                trans.pesapal_order_tracking_id = payment_response['order_tracking_id']
                trans.save()
                
                response_data = {
                    'message': 'Payment required to start session',
                    'payment_required': True,
                    'redirect_url': payment_response['redirect_url'],
                    'order_tracking_id': payment_response['order_tracking_id'],
                    'merchant_reference': merchant_reference
                }
                record_command(
                    request.user,
                    command_request_data,
                    response_data,
                    status.HTTP_200_OK,
                )
                return Response(response_data, status=status.HTTP_200_OK)
            
            else:
                return Response({'error': f'Unsupported payment method: {payment_method}'}, status=status.HTTP_400_BAD_REQUEST)
            
        except Exception as e:
            logger = logging.getLogger(__name__)
            logger.error(f"StartParkingAPIView EXCEPTION: {str(e)}", exc_info=True)
            return Response({
                'error': f'Failed to start parking: {str(e)}'
            }, status=status.HTTP_400_BAD_REQUEST)

class EndParkingAPIView(APIView):
    """End an active parking session"""
    permission_classes = [IsAuthenticated]
    
    @transaction.atomic
    def post(self, request):
        serializer = EndParkingSerializer(data=request.data)
        if not serializer.is_valid():
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

        command_request_data = command_request(request, 'stop')
        if command_request_data is not None:
            get_user_model().objects.select_for_update().get(pk=request.user.pk)
            replay = replay_command(request.user, command_request_data)
            if replay is not None:
                return replay
        
        try:
            session = ParkingSession.objects.filter(
                id=serializer.validated_data['session_id'],
                vehicle__user=request.user
            ).first()
            
            if not session:
                return Response({
                    'error': 'Parking session not found'
                }, status=status.HTTP_404_NOT_FOUND)
                
            if session.status in [ParkingStatus.COMPLETED, ParkingStatus.EXPIRED, ParkingStatus.CANCELLED]:
                response_data = {
                    'message': 'Parking session already ended',
                    'session': ParkingSessionSerializer(session).data,
                    'amount_due': float(session.final_cost)
                }
                record_command(
                    request.user,
                    command_request_data,
                    response_data,
                    status.HTTP_200_OK,
                    parking_session=session,
                )
                return Response(response_data, status=status.HTTP_200_OK)
            
            session.end_session()
            response_data = {
                'message': 'Parking session ended successfully',
                'session': ParkingSessionSerializer(session).data,
                'amount_due': float(session.final_cost)
            }
            record_command(
                request.user,
                command_request_data,
                response_data,
                status.HTTP_200_OK,
                parking_session=session,
            )
            return Response(response_data, status=status.HTTP_200_OK)
            
        except Exception as e:
            print(f"DEBUG ERROR: {str(e)}")
            return Response({
                'error': str(e)
            }, status=status.HTTP_400_BAD_REQUEST)

class ExtendParkingAPIView(APIView):
    """Extend an active parking session"""
    permission_classes = [IsAuthenticated]
    
    @transaction.atomic
    def post(self, request):
        serializer = ExtendParkingSerializer(data=request.data)
        if not serializer.is_valid():
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

        command_request_data = command_request(request, 'extend')
        if command_request_data is not None:
            get_user_model().objects.select_for_update().get(pk=request.user.pk)
            replay = replay_command(request.user, command_request_data)
            if replay is not None:
                return replay

        session_id = serializer.validated_data['session_id']
        additional_hours_decimal = serializer.validated_data['additional_hours']
        
        try:
            session = ParkingSession.objects.get(
                id=session_id,
                vehicle__user=request.user,
                status=ParkingStatus.ACTIVE
            )
            
            if not getattr(session, 'can_extend', True):
                return Response({
                    'error': 'This session cannot be extended because the slot is reserved for another user.'
                }, status=status.HTTP_400_BAD_REQUEST)
            
            extension = timedelta(hours=float(additional_hours_decimal))
            extended_end_time = session.planned_end_time + extension
            if (
                extended_end_time - session.start_time
                > timedelta(hours=session.zone.max_duration_hours)
            ):
                return Response(
                    {
                        'error': (
                            f'The maximum parking duration in this zone is '
                            f'{session.zone.max_duration_hours} hours.'
                        )
                    },
                    status=status.HTTP_400_BAD_REQUEST,
                )

            hourly_rate = session.zone.get_current_hourly_rate(session.start_time)
            additional_cost = (
                hourly_rate * additional_hours_decimal
            ).quantize(Decimal('0.01'))
            
            user = request.user
            if user.wallet_balance < additional_cost:
                return Response({
                    'error': f'Insufficient balance. Need {additional_cost}, but only have {user.wallet_balance}'
                }, status=status.HTTP_400_BAD_REQUEST)
            
            wallet_tx = user.adjust_wallet_balance(
                -additional_cost,
                transaction_type='payment',
                description=(
                    f"Extension of {additional_hours_decimal}h for "
                    f"{session.zone.name}"
                )
            )
            wallet_tx.metadata.update({'session_id': str(session.id), 'type': 'extension'})
            wallet_tx.save(update_fields=['metadata'])
            session.planned_end_time = extended_end_time
            session.estimated_cost += additional_cost
            session.save()
            
            from apps.notifications.notification_triggers import notify_parking_extended
            notify_parking_extended(
                session,
                float(additional_hours_decimal),
                additional_cost,
            )
            
            response_data = {
                'message': 'Parking session extended successfully',
                'session': ParkingSessionSerializer(session).data,
                'new_end_time': session.planned_end_time,
                'additional_cost': float(additional_cost)
            }
            record_command(
                request.user,
                command_request_data,
                response_data,
                status.HTTP_200_OK,
                parking_session=session,
            )
            return Response(response_data, status=status.HTTP_200_OK)
            
        except ParkingSession.DoesNotExist:
            return Response({
                'error': 'Parking session not found'
            }, status=status.HTTP_404_NOT_FOUND)
        except Exception as e:
            print(f"DEBUG ERROR: {str(e)}")
            return Response({
                'error': str(e)
            }, status=status.HTTP_400_BAD_REQUEST)

class CancelParkingSessionAPIView(APIView):
    """Cancel an active parking session and refund remaining time to wallet"""
    permission_classes = [IsAuthenticated]
    
    @transaction.atomic
    def post(self, request):
        session_id = request.data.get('session_id')
        
        if not session_id:
            return Response({
                'error': 'session_id is required'
            }, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            session = ParkingSession.objects.get(
                id=session_id,
                vehicle__user=request.user,
                status=ParkingStatus.ACTIVE
            )

            refund_amount = session.cancel_session()
            
            return Response({
                'message': 'Parking session cancelled successfully',
                'refund_amount': float(refund_amount),
                'new_balance': float(request.user.wallet_balance),
                'session': ParkingSessionSerializer(session).data
            }, status=status.HTTP_200_OK)
            
        except ParkingSession.DoesNotExist:
            return Response({
                'error': 'Active parking session not found'
            }, status=status.HTTP_404_NOT_FOUND)
        except Exception as e:
            return Response({
                'error': str(e)
            }, status=status.HTTP_400_BAD_REQUEST)

class UserParkingSessionsAPIView(generics.ListAPIView):
    """List user's parking sessions (active and history)"""
    permission_classes = [IsAuthenticated]
    serializer_class = ParkingSessionSerializer
    
    def get_queryset(self):
        queryset = ParkingSession.objects.filter(
            vehicle__user=self.request.user
        ).select_related('zone__country', 'vehicle', 'parking_slot')
        session_type = self.request.query_params.get('type', 'all')
        if session_type == 'active':
            queryset = queryset.filter(status=ParkingStatus.ACTIVE)
        elif session_type == 'completed':
            queryset = queryset.filter(status=ParkingStatus.COMPLETED)
        elif session_type == 'expired':
            queryset = queryset.filter(status=ParkingStatus.EXPIRED)
        
        return queryset.order_by('-created_at')

class ParkingSessionNoteAPIView(APIView):
    permission_classes = [IsAuthenticated]

    def patch(self, request, session_id):
        note = request.data.get('note')
        if not isinstance(note, str) or len(note) > 2000:
            return Response(
                {'error': 'A session note of at most 2000 characters is required.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        session = get_object_or_404(
            ParkingSession,
            id=session_id,
            vehicle__user=request.user,
        )
        session.user_note = note.strip()
        session.save(update_fields=['user_note', 'updated_at'])
        return Response(
            {'session_id': str(session.id), 'note': session.user_note},
            status=status.HTTP_200_OK,
        )

class ParkingSessionReceiptAPIView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request, session_id):
        session = get_object_or_404(
            ParkingSession.objects.select_related('vehicle', 'zone', 'country'),
            id=session_id,
            vehicle__user=request.user,
        )
        recipient = (request.user.email or '').strip()
        if not recipient:
            return Response(
                {'error': 'Add an email address to your profile before requesting a receipt.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        currency = (
            session.country.currency
            if session.country_id and session.country
            else 'UGX'
        )
        amount = session.final_cost or session.estimated_cost
        duration = session.duration_minutes
        german = request.data.get('locale') == 'de'
        subject = (
            f'Parkbeleg - {session.zone.name}'
            if german
            else f'Parking receipt - {session.zone.name}'
        )
        message = (
            f'Zone: {session.zone.name}\n'
            f'Fahrzeug: {session.vehicle.license_plate}\n'
            f'Dauer: {duration} Minuten\n'
            f'Gesamt: {amount} {currency}\n'
            f'Beginn: {session.start_time.isoformat()}\n'
            if german
            else (
                f'Zone: {session.zone.name}\n'
                f'Vehicle: {session.vehicle.license_plate}\n'
                f'Duration: {duration} minutes\n'
                f'Total: {amount} {currency}\n'
                f'Started: {session.start_time.isoformat()}\n'
            )
        )
        send_mail(
            subject=subject,
            message=message,
            from_email=None,
            recipient_list=[recipient],
            fail_silently=False,
        )
        return Response(
            {
                'message': (
                    'Parkbeleg gesendet.'
                    if german
                    else 'Parking receipt sent.'
                )
            },
            status=status.HTTP_200_OK,
        )

from apps.parking.services.reservation_service import ReservationService

class CreateReservationAPIView(APIView):
    """Create a parking reservation"""
    permission_classes = [IsAuthenticated]
    
    def post(self, request):
        serializer = CreateReservationSerializer(data=request.data)
        if not serializer.is_valid():
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            vehicle = request.user.vehicles.get(id=serializer.validated_data['vehicle_id'], is_active=True)
            zone = Zone.objects.get(id=serializer.validated_data['zone_id'], is_active=True)
            start_time = serializer.validated_data.get('reserved_from') or serializer.validated_data.get('start_time')
            end_time = serializer.validated_data.get('reserved_until') or serializer.validated_data.get('end_time')
            
            if not start_time or not end_time:
                 return Response({'error': 'Start and end times are required'}, status=status.HTTP_400_BAD_REQUEST)
            
            if start_time >= end_time:
                return Response({
                    'error': 'End time must be after start time'
                }, status=status.HTTP_400_BAD_REQUEST)
            
            if start_time < timezone.now() - timedelta(minutes=10):
                return Response({
                    'error': 'Cannot create reservation in the past'
                }, status=status.HTTP_400_BAD_REQUEST)
            
            existing_reservation = Reservation.objects.filter(
                vehicle=vehicle,
                zone=zone,
                status='pending_payment',
                reserved_from=start_time,
                reserved_until=end_time
            ).first()

            if existing_reservation:
                 return Response({
                    'message': 'Pending reservation found',
                    'reservation': ReservationSerializer(existing_reservation).data
                }, status=status.HTTP_200_OK)

            reservation = ReservationService.create_reservation(
                vehicle=vehicle,
                zone=zone,
                start_time=start_time,
                end_time=end_time,
                confirm_immediately=serializer.validated_data.get('confirm_immediately', False),
                payment_method=serializer.validated_data.get('payment_method', 'wallet')
            )
            
            return Response({
                'message': 'Reservation created successfully',
                'reservation': ReservationSerializer(reservation).data
            }, status=status.HTTP_201_CREATED)
            
        except Exception as e:
            logger = logging.getLogger(__name__)
            logger.error(f"CreateReservationAPIView: Error: {str(e)}", exc_info=True)
            return Response({
                'error': str(e)
            }, status=status.HTTP_400_BAD_REQUEST)

class StartParkingFromReservationAPIView(APIView):
    """
    Start a parking session from an existing confirmed reservation.
    Requires user to be within the zone radius.
    """
    permission_classes = [IsAuthenticated]

    @transaction.atomic
    def post(self, request, reservation_id):
        
        try:
            reservation = Reservation.objects.get(
                id=reservation_id, 
                vehicle__user=request.user,
                status='confirmed'
            )
            


            if ParkingSession.objects.filter(vehicle=reservation.vehicle, status=ParkingStatus.ACTIVE).exists():
                 return Response({'error': 'An active session already exists for this vehicle'}, status=status.HTTP_400_BAD_REQUEST)

            session = ParkingSession.objects.create(
                vehicle=reservation.vehicle,
                zone=reservation.zone,
                parking_slot=reservation.parking_slot,
                start_time=timezone.now(),
                planned_end_time=reservation.reserved_until,
                estimated_cost=reservation.cost,
                status=ParkingStatus.ACTIVE
            )
            
            reservation.status = 'completed'
            reservation.save()
            
            from apps.notifications.notification_triggers import notify_parking_started
            notify_parking_started(session)
            
            return Response({
                'message': 'Parking started from reservation',
                'session': ParkingSessionSerializer(session).data
            }, status=status.HTTP_201_CREATED)

        except Reservation.DoesNotExist:
            return Response({'error': 'Confirmed reservation not found'}, status=status.HTTP_404_NOT_FOUND)
        except Exception as e:
            return Response({'error': str(e)}, status=status.HTTP_400_BAD_REQUEST)

class UserReservationsAPIView(generics.ListAPIView):
    """List user's parking reservations"""
    permission_classes = [IsAuthenticated]
    serializer_class = ReservationSerializer
    
    def get_queryset(self):
        user_vehicles = self.request.user.vehicles.filter(is_active=True)
        return Reservation.objects.filter(
            vehicle__in=user_vehicles
        ).select_related('vehicle', 'zone', 'parking_slot').order_by('-created_at')

class CancelReservationAPIView(APIView):
    """Cancel a reservation"""
    permission_classes = [IsAuthenticated]
    
    def post(self, request, reservation_id):
        try:
            reservation = Reservation.objects.get(
                id=reservation_id,
                vehicle__user=request.user
            )
            
            ReservationService.cancel_reservation(reservation)
            
            return Response({
                'message': 'Reservation cancelled successfully',
                'reservation': ReservationSerializer(reservation).data
            }, status=status.HTTP_200_OK)
            
        except Reservation.DoesNotExist:
            return Response({
                'error': 'Reservation not found'
            }, status=status.HTTP_404_NOT_FOUND)
        except Exception as e:
            return Response({
                'error': str(e)
            }, status=status.HTTP_400_BAD_REQUEST)

class ConfirmReservationWalletAPIView(APIView):
    """Confirm a reservation using wallet balance"""
    permission_classes = [IsAuthenticated]
    
    @transaction.atomic
    def post(self, request, reservation_id):
        try:
            reservation = Reservation.objects.get(
                id=reservation_id,
                vehicle__user=request.user
            )
            
            if reservation.status != 'pending_payment':
                return Response({
                    'error': f'Reservation is in status {reservation.status}, not pending payment'
                }, status=status.HTTP_400_BAD_REQUEST)
            
            if request.user.wallet_balance < reservation.cost:
                return Response({
                    'error': 'Insufficient wallet balance'
                }, status=status.HTTP_400_BAD_REQUEST)
            
            ReservationService.confirm_reservation(reservation, payment_method='wallet')
            
            return Response({
                'message': 'Reservation confirmed with wallet',
                'reservation': ReservationSerializer(reservation).data
            }, status=status.HTTP_200_OK)
            
        except Reservation.DoesNotExist:
            return Response({
                'error': 'Reservation not found'
            }, status=status.HTTP_404_NOT_FOUND)
        except Exception as e:
            return Response({
                'error': str(e)
            }, status=status.HTTP_400_BAD_REQUEST)

class PricingRuleListCreateAPIView(generics.ListCreateAPIView):
    """List and create pricing rules for a zone (zone owners only)"""
    permission_classes = [IsAuthenticated]
    serializer_class = PricingRuleSerializer

    def get_queryset(self):
        zone_id = self.kwargs.get('zone_id')
        return PricingRule.objects.filter(zone_id=zone_id, zone__owner=self.request.user)

    def get_serializer_class(self):
        if self.request.method == 'POST':
            rule_type = self.request.data.get('rule_type')
            if rule_type == 'time_based':
                return TimeBasedPricingRuleSerializer
            elif rule_type == 'demand_based':
                return DemandBasedPricingRuleSerializer
            elif rule_type == 'special_event':
                return SpecialEventPricingRuleSerializer
        return PricingRuleSerializer

    def perform_create(self, serializer):
        zone_id = self.kwargs.get('zone_id')
        zone = Zone.objects.get(id=zone_id, owner=self.request.user)
        serializer.save(zone=zone)

class PricingRuleDetailAPIView(generics.RetrieveUpdateDestroyAPIView):
    """Retrieve, update, or delete a pricing rule (zone owners only)"""
    permission_classes = [IsAuthenticated]
    serializer_class = PricingRuleSerializer

    def get_queryset(self):
        return PricingRule.objects.filter(zone__owner=self.request.user)

    def get_serializer_class(self):
        instance = self.get_object()
        if isinstance(instance, TimeBasedPricingRule):
            return TimeBasedPricingRuleSerializer
        elif isinstance(instance, DemandBasedPricingRule):
            return DemandBasedPricingRuleSerializer
        elif isinstance(instance, SpecialEventPricingRule):
            return SpecialEventPricingRuleSerializer
        return PricingRuleSerializer

class ZoneCurrentRateAPIView(APIView):
    """Get the current hourly rate for a zone (considering dynamic pricing)"""
    permission_classes = [IsAuthenticated]

    def get(self, request, zone_id):
        try:
            zone = Zone.objects.get(id=zone_id, is_active=True)
            current_rate = zone.get_current_hourly_rate()
            applicable_rules = []

            for rule in zone.pricing_rules.filter(is_active=True).order_by('-priority'):
                if rule.is_applicable():
                    applicable_rules.append({
                        'id': rule.id,
                        'name': rule.name,
                        'rule_type': rule.rule_type,
                        'hourly_rate': float(rule.hourly_rate),
                        'priority': rule.priority
                    })

            return Response({
                'zone_id': zone_id,
                'zone_name': zone.name,
                'base_rate': float(zone.hourly_rate),
                'current_rate': float(current_rate),
                'supports_dynamic_pricing': zone.supports_dynamic_pricing,
                'applicable_rules': applicable_rules
            }, status=status.HTTP_200_OK)

        except Zone.DoesNotExist:
            return Response({
                'error': 'Zone not found'
            }, status=status.HTTP_404_NOT_FOUND)

class ZoneEditAPIView(generics.RetrieveUpdateAPIView):
    """Retrieve and update comprehensive zone details (zone owners only)"""
    permission_classes = [IsAuthenticated]
    serializer_class = ZoneEditSerializer

    def get_queryset(self):
        return Zone.objects.filter(owner=self.request.user, is_active=True)

    def perform_update(self, serializer):
        zone = serializer.save()
        logger.info(f"Zone {zone.id} updated by owner {self.request.user.id}: {serializer.validated_data}")
        
        if 'supports_dynamic_pricing' in serializer.validated_data:
            new_dynamic_pricing = serializer.validated_data['supports_dynamic_pricing']
            if new_dynamic_pricing != zone.supports_dynamic_pricing:
                action = "enabled" if new_dynamic_pricing else "disabled"
                logger.info(f"Dynamic pricing {action} for zone {zone.id} by owner {self.request.user.id}")
