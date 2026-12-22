from django.db import transaction
from django.db.models import Q
from django.utils import timezone
from datetime import timedelta
from decimal import Decimal
import uuid
import logging
from typing import Optional
from apps.parking.models import Zone, Reservation, ParkingSession, ParkingSlot
from apps.common.constants import ParkingStatus, SlotStatus, TransactionStatus
from apps.payments.models import WalletTransaction, Transaction, Invoice
from apps.notifications.notification_triggers import notify_reservation_confirmed, notify_reservation_cancelled

logger = logging.getLogger(__name__)


def _charge_wallet(user, amount: Decimal) -> None:
    if user.country_id:
        from apps.accounts.models import Wallet

        wallet, _ = Wallet.all_objects.select_for_update().get_or_create(
            user=user,
            country_id=user.country_id,
        )
        if wallet.balance < amount:
            raise ValueError("Insufficient wallet balance for this reservation.")
        wallet.balance -= amount
        wallet.save(update_fields=['balance'])
        user.clear_wallet_cache()
        return

    from apps.accounts.models import User

    locked_user = User.objects.select_for_update().get(pk=user.pk)
    if locked_user.wallet_balance_legacy < amount:
        raise ValueError("Insufficient wallet balance for this reservation.")
    locked_user.wallet_balance_legacy -= amount
    locked_user.save(update_fields=['wallet_balance_legacy'])
    user.wallet_balance_legacy = locked_user.wallet_balance_legacy


class ReservationService:
    @staticmethod
    def check_availability(zone: Zone, start_time: timezone.datetime, end_time: timezone.datetime) -> bool:
        """
        Check if there are available slots in the zone for the given time range.
        This is a complex check involving:
        1. Total capacity
        2. Existing confirmed reservations overlapping the period
        3. Active parking sessions overlapping the start period
        """
        total_capacity = zone.capacity
        if total_capacity <= 0:
            return False

        overlapping_reservations = Reservation.objects.filter(
            zone=zone,
            status__in=['confirmed', 'pending_payment'],
            reserved_from__lt=end_time,
            reserved_until__gt=start_time
        ).count()

        active_sessions = 0
        if start_time < timezone.now() + timedelta(hours=1):
             active_sessions = ParkingSession.objects.filter(
                zone=zone,
                status=ParkingStatus.ACTIVE
            ).count()

        available_slots = total_capacity - (overlapping_reservations + active_sessions)
        
        return available_slots > 0

    @staticmethod
    @transaction.atomic
    def create_reservation(
        vehicle, 
        zone: Zone, 
        start_time: timezone.datetime, 
        end_time: timezone.datetime,
        confirm_immediately: bool = False,
        payment_method: str = 'wallet'
    ) -> Reservation:
        """
        Create a reservation with concurrency locking.
        If confirm_immediately is True and payment_method is 'wallet', 
        it performs the payment and confirms the reservation atomically.
        """
        if not zone.is_reservable:
            raise ValueError(
                "Reservations are only available at participating private and event zones."
            )

        if end_time <= start_time:
            raise ValueError("Reservation end time must be after its start time.")

        duration_seconds = (end_time - start_time).total_seconds()
        duration_hours = Decimal(str(duration_seconds / 3600))
        if duration_hours < Decimal('0.25'):
            raise ValueError("Reservations must be at least 15 minutes long.")
        if duration_hours > zone.max_duration_hours:
            raise ValueError(
                f"Reservation duration cannot exceed {zone.max_duration_hours} hours."
            )

        parking_slot = ParkingSlot.objects.filter(
            zone=zone,
            status=SlotStatus.AVAILABLE
        ).select_for_update(skip_locked=True).first()

        if not parking_slot:
            if not ReservationService.check_availability(zone, start_time, end_time):
                raise ValueError("No parking slots available for the selected time.")
            
            _ = Zone.objects.select_for_update().get(id=zone.id)
            
        base_cost = (duration_hours * zone.hourly_rate).quantize(Decimal('0.01'))
        service_fee = (base_cost * Decimal('0.05')).quantize(Decimal('0.01'))
        total_cost = base_cost + service_fee
        reservation = Reservation.objects.create(
            vehicle=vehicle,
            zone=zone,
            parking_slot=parking_slot,
            reserved_from=start_time,
            reserved_until=end_time,
            cost=total_cost,
            service_fee=service_fee,
            status='pending_payment'
        )

        if parking_slot:
            parking_slot.status = SlotStatus.RESERVED 
            parking_slot.save()

        if confirm_immediately and payment_method == 'wallet':
            user = vehicle.user
            _charge_wallet(user, total_cost)
            
            WalletTransaction.objects.create(
                user=user,
                amount=total_cost,
                transaction_type='payment',
                status=TransactionStatus.COMPLETED,
                description=f"Immediate reservation for {zone.name}",
                metadata={'reservation_id': str(reservation.id)}
            )
            trans = Transaction.objects.create(
                user=user,
                reservation=reservation,
                amount=total_cost,
                status=TransactionStatus.COMPLETED,
                idempotency_key=str(uuid.uuid4()),
                processor_response={'source': 'reservation_wallet_immediate'},
            )
            Invoice.objects.get_or_create(
                transaction=trans,
                defaults={
                    'invoice_number': f"INV-{str(trans.id).replace('-', '')[:12].upper()}",
                },
            )
            
            reservation.payment_reference = 'WALLET'
            reservation.status = 'confirmed'
            reservation.is_active = True
            reservation.save()
            
            notify_reservation_confirmed(reservation)
        else:
            from apps.parking.tasks import expire_reservation_task
            expire_reservation_task.apply_async((reservation.id,), countdown=900)

        return reservation

    @staticmethod
    @transaction.atomic
    def confirm_reservation(reservation: Reservation, payment_method='wallet') -> Reservation:
        if reservation.status != 'pending_payment':
            raise ValueError("Reservation is not pending payment")

        user = reservation.vehicle.user

        if payment_method == 'wallet':
            _charge_wallet(user, reservation.cost)
            
            WalletTransaction.objects.create(
                user=user,
                amount=reservation.cost,
                transaction_type='payment',
                status=TransactionStatus.COMPLETED,
                description=f"Reservation for {reservation.zone.name}",
                metadata={'reservation_id': str(reservation.id)}
            )
            trans = Transaction.objects.create(
                user=user,
                reservation=reservation,
                amount=reservation.cost,
                status=TransactionStatus.COMPLETED,
                idempotency_key=str(uuid.uuid4()),
                processor_response={'source': 'reservation_wallet_confirm'},
            )
            Invoice.objects.get_or_create(
                transaction=trans,
                defaults={
                    'invoice_number': f"INV-{str(trans.id).replace('-', '')[:12].upper()}",
                },
            )
            
            reservation.payment_reference = 'WALLET'

        reservation.status = 'confirmed'
        reservation.is_active = True
        reservation.save()
        notify_reservation_confirmed(reservation)
        
        from apps.parking.tasks import check_reservation_attendance
        eta = reservation.reserved_from + timedelta(minutes=30)
        if eta > timezone.now():
            check_reservation_attendance.apply_async((reservation.id,), eta=eta)
        else:
            check_reservation_attendance.apply_async((reservation.id,), countdown=60)
        
        return reservation

    @staticmethod
    @transaction.atomic
    def cancel_reservation(reservation: Reservation) -> None:
        if reservation.status in ['cancelled', 'expired', 'completed']:
            return

        now = timezone.now()
        if reservation.reserved_from - now < timedelta(hours=1):
            raise ValueError("Reservations cannot be cancelled within 1 hour of the start time.")

        user = reservation.vehicle.user
        country = user.country

        if reservation.status == 'confirmed':
             refund_amount = reservation.cost - reservation.service_fee
             
             if refund_amount > 0:
                 from django.db.models import F
                 if country:
                     from apps.accounts.models import Wallet
                     wallet, _ = Wallet.objects.get_or_create(user=user, country=country)
                     wallet.balance = F('balance') + refund_amount
                     wallet.save(update_fields=['balance'])
                 else:
                     user.wallet_balance_legacy = F('wallet_balance_legacy') + refund_amount
                     user.save(update_fields=['wallet_balance_legacy'])
                 
                 WalletTransaction.objects.create(
                    user=user,
                    amount=refund_amount,
                    transaction_type='refund',
                    status=TransactionStatus.COMPLETED,
                    description=f"Full refund for cancelled reservation {reservation.id}.",
                    metadata={
                        'reservation_id': str(reservation.id),
                        'original_cost': float(reservation.cost)
                    }
                )

        reservation.status = 'cancelled'
        reservation.is_active = False
        reservation.save()
        
        from apps.notifications.notification_triggers import notify_reservation_cancelled
        notify_reservation_cancelled(reservation)
