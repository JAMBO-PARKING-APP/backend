import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:parking_user_app/core/location_service.dart';

void main() {
  late GeolocatorPlatform originalPlatform;
  late _FakeGeolocatorPlatform platform;

  setUp(() {
    originalPlatform = GeolocatorPlatform.instance;
    platform = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = platform;
  });

  tearDown(() {
    GeolocatorPlatform.instance = originalPlatform;
  });

  test('requests location permission when a session needs location', () async {
    final result = await LocationService().getCurrentPosition(
      requestPermissionIfNeeded: true,
    );

    expect(platform.permissionRequestCount, 1);
    expect(platform.positionRequestCount, 1);
    expect(result.status, LocationAccessStatus.unavailable);
  });

  test('does not request permission while browsing zones', () async {
    final result = await LocationService().getCurrentPosition();

    expect(platform.permissionRequestCount, 0);
    expect(platform.positionRequestCount, 0);
    expect(result.status, LocationAccessStatus.permissionDenied);
  });

  test('reports permanently denied location access', () async {
    platform.requestedPermission = LocationPermission.deniedForever;

    final result = await LocationService().getCurrentPosition(
      requestPermissionIfNeeded: true,
    );

    expect(platform.permissionRequestCount, 1);
    expect(platform.positionRequestCount, 0);
    expect(result.status, LocationAccessStatus.permissionDeniedForever);
  });
}

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  LocationPermission requestedPermission = LocationPermission.whileInUse;
  int permissionRequestCount = 0;
  int positionRequestCount = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;

  @override
  Future<LocationPermission> requestPermission() async {
    permissionRequestCount++;
    return requestedPermission;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    positionRequestCount++;
    throw TimeoutException('No test position available.');
  }
}
