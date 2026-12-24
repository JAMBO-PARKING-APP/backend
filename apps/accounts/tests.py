from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework.test import APIRequestFactory, force_authenticate

from apps.accounts.api_views_v2 import VehicleDetailAPIView
from apps.accounts.models import Vehicle


class VehicleRemovalTests(TestCase):
    def setUp(self):
        self.user = get_user_model().objects.create_user(
            phone='+256700123456',
            first_name='Test',
            last_name='Driver',
            password='test-password',
        )
        self.factory = APIRequestFactory()
        self.view = VehicleDetailAPIView.as_view()

    def delete_vehicle(self, vehicle):
        request = self.factory.delete(f'/vehicles/{vehicle.pk}/')
        force_authenticate(request, user=self.user)
        return self.view(request, pk=vehicle.pk)

    def create_vehicle(self, plate, is_default=False):
        return Vehicle.objects.create(
            user=self.user,
            license_plate=plate,
            make='',
            model='',
            color='',
            is_default=is_default,
        )

    def test_cannot_remove_the_only_active_vehicle(self):
        vehicle = self.create_vehicle('TEST001', is_default=True)

        response = self.delete_vehicle(vehicle)

        self.assertEqual(response.status_code, 400)
        vehicle.refresh_from_db()
        self.assertTrue(vehicle.is_active)

    def test_removing_default_vehicle_promotes_another_active_vehicle(self):
        default = self.create_vehicle('TEST002', is_default=True)
        replacement = self.create_vehicle('TEST003')

        response = self.delete_vehicle(default)

        self.assertEqual(response.status_code, 204)
        replacement.refresh_from_db()
        self.assertTrue(replacement.is_default)
