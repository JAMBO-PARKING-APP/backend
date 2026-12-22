from django.test import SimpleTestCase

from apps.parking.models import Zone, ZoneType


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
