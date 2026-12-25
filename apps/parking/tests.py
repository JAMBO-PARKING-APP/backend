from datetime import timedelta
from uuid import uuid4
from types import SimpleNamespace
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.db import IntegrityError, transaction
from django.test import SimpleTestCase, TestCase
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APIClient

from apps.accounts.models import Vehicle
from apps.parking.models import ParkingCommand, Zone, ZoneType
from apps.parking.serializers_v2 import (
    CreateReservationSerializer,
    ExtendParkingSerializer,
)
from apps.parking.services.idempotency import command_request, replay_command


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

    def test_reservations_are_controlled_by_the_zone_setting(self):
        zone = self.make_zone(ZoneType.COMPANY)

        self.assertTrue(zone.is_reservable)
        self.assertFalse(
            self.make_zone(ZoneType.COMPANY, supports_reservations=False).is_reservable
        )

    def test_private_and_event_zones_are_reservable_when_enabled(self):
        self.assertTrue(self.make_zone(ZoneType.PRIVATE).is_reservable)
        self.assertTrue(self.make_zone(ZoneType.EVENT).is_reservable)
        self.assertFalse(
            self.make_zone(ZoneType.EVENT, supports_reservations=False).is_reservable
        )


class ReservationCreationTests(TestCase):
    def test_enabled_zone_accepts_valid_reservation_through_api(self):
        user = get_user_model().objects.create_user(
            phone='+256700123457',
            first_name='Reservation',
            last_name='Driver',
            password='test-password',
        )
        vehicle = Vehicle.objects.create(user=user, license_plate='RESERVE123')
        zone = Zone.objects.create(
            name='Reservation Enabled Company Zone',
            hourly_rate=10,
            latitude=0,
            longitude=0,
            total_slots=1,
            zone_type=ZoneType.COMPANY,
            supports_reservations=True,
        )
        starts_at = timezone.now() + timedelta(hours=1)
        client = APIClient()
        client.force_authenticate(user=user)

        with patch('apps.parking.tasks.expire_reservation_task.apply_async'):
            response = client.post(
                reverse('create-reservation'),
                {
                    'vehicle_id': str(vehicle.pk),
                    'zone_id': str(zone.pk),
                    'reserved_from': starts_at.isoformat(),
                    'reserved_until': (starts_at + timedelta(hours=1)).isoformat(),
                },
                format='json',
            )

        self.assertEqual(response.status_code, 201, response.data)
        self.assertEqual(response.data['reservation']['status'], 'pending_payment')
        self.assertEqual(zone.reservations.count(), 1)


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


class ParkingCommandIdempotencyTests(SimpleTestCase):
    def test_request_fingerprint_ignores_body_key_and_tracks_payload(self):
        request = SimpleNamespace(
            data={'idempotency_key': 'retry-1', 'session_id': 'session-1'},
            headers={},
        )
        retry = SimpleNamespace(
            data={'idempotency_key': 'retry-1', 'session_id': 'session-1'},
            headers={},
        )
        changed = SimpleNamespace(
            data={'idempotency_key': 'retry-1', 'session_id': 'session-2'},
            headers={},
        )

        command = command_request(request, 'stop')
        retry_command = command_request(retry, 'stop')
        changed_command = command_request(changed, 'stop')

        self.assertEqual(command, retry_command)
        self.assertNotEqual(command[2], changed_command[2])

    def test_replay_returns_stored_response_for_same_command(self):
        command = ('retry-1', 'stop', 'request-fingerprint')
        stored = SimpleNamespace(
            action='stop',
            request_fingerprint='request-fingerprint',
            response_data={'session_id': 'session-1'},
            response_status=200,
        )
        with patch(
            'apps.parking.services.idempotency.ParkingCommand.objects.filter'
        ) as filter_commands:
            filter_commands.return_value.first.return_value = stored
            response = replay_command(SimpleNamespace(id='user-1'), command)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data, stored.response_data)

    def test_replay_rejects_key_reuse_with_different_payload(self):
        command = ('retry-1', 'stop', 'new-fingerprint')
        stored = SimpleNamespace(
            action='stop',
            request_fingerprint='original-fingerprint',
            response_data={},
            response_status=200,
        )
        with patch(
            'apps.parking.services.idempotency.ParkingCommand.objects.filter'
        ) as filter_commands:
            filter_commands.return_value.first.return_value = stored
            response = replay_command(SimpleNamespace(id='user-1'), command)

        self.assertEqual(response.status_code, 409)


class ParkingCommandPersistenceTests(TestCase):
    def test_idempotency_key_is_unique_for_each_user(self):
        user = get_user_model().objects.create_user(
            phone='+256700123456',
            first_name='Test',
            last_name='Driver',
            password='test-password',
        )
        command = {
            'user': user,
            'idempotency_key': 'start-request-1',
            'action': 'start',
            'request_fingerprint': 'f' * 64,
            'response_data': {'ok': True},
        }
        ParkingCommand.objects.create(**command)

        with self.assertRaises(IntegrityError):
            with transaction.atomic():
                ParkingCommand.objects.create(**command)

        self.assertEqual(ParkingCommand.objects.filter(user=user).count(), 1)
