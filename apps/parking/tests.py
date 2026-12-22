from datetime import timedelta
from uuid import uuid4

from django.test import SimpleTestCase
from django.utils import timezone

from apps.parking.models import Zone, ZoneType
from apps.parking.serializers_v2 import (
    CreateReservationSerializer,
    ExtendParkingSerializer,
)


class ZoneReservationPolicyTests(SimpleTestCase):
    def make_zone(self, zone_type, supports_reservations=True):
        return Zone(
            name='Test zone',
            hourly_rate=0,
            latitude=0,
            longitude=0,
            zone_type=zone_type,
            supports_reservations=supports_reservations,
        )

    def test_public_paid_zones_are_not_reservable(self):
        zone = self.make_zone(ZoneType.COMPANY)

        self.assertFalse(zone.is_reservable)

    def test_private_and_event_zones_require_reservations_enabled(self):
        self.assertTrue(self.make_zone(ZoneType.PRIVATE).is_reservable)
        self.assertTrue(self.make_zone(ZoneType.EVENT).is_reservable)
        self.assertFalse(
            self.make_zone(ZoneType.EVENT, supports_reservations=False).is_reservable
        )


class ParkingDurationValidationTests(SimpleTestCase):
    def reservation_payload(self, duration):
        starts_at = timezone.now() + timedelta(hours=1)
        return {
            'vehicle_id': str(uuid4()),
            'zone_id': str(uuid4()),
            'reserved_from': starts_at.isoformat(),
            'reserved_until': (starts_at + duration).isoformat(),
        }

    def test_reservation_requires_a_positive_fifteen_minute_window(self):
        short = CreateReservationSerializer(
            data=self.reservation_payload(timedelta(minutes=14))
        )
        reversed_window = CreateReservationSerializer(
            data=self.reservation_payload(timedelta(minutes=-1))
        )
        valid = CreateReservationSerializer(
            data=self.reservation_payload(timedelta(minutes=15))
        )

        self.assertFalse(short.is_valid())
        self.assertFalse(reversed_window.is_valid())
        self.assertTrue(valid.is_valid(), valid.errors)

    def test_session_extension_rejects_zero_or_negative_duration(self):
        for duration in ('0', '-0.25'):
            with self.subTest(duration=duration):
                serializer = ExtendParkingSerializer(
                    data={
                        'session_id': str(uuid4()),
                        'additional_hours': duration,
                    }
                )
                self.assertFalse(serializer.is_valid())

    def test_session_extension_accepts_a_fifteen_minute_increment(self):
        serializer = ExtendParkingSerializer(
            data={
                'session_id': str(uuid4()),
                'additional_hours': '0.25',
            }
        )

        self.assertTrue(serializer.is_valid(), serializer.errors)
