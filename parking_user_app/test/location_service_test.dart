import 'dart:async';

import 'package:flutter/services.dart';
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

  test(
    'uses a recent accurate last-known fix after a current fix times out',
    () async {
      final lastKnown = _position(
        timestamp: DateTime.now().subtract(const Duration(seconds: 30)),
        accuracy: 20,
      );
      platform.lastKnownPosition = lastKnown;

      final result = await LocationService().getCurrentPosition(
        requestPermissionIfNeeded: true,
      );

      expect(result.isAvailable, isTrue);
      expect(result.position, lastKnown);
    },
  );

  test('does not use an old last-known fix after a timeout', () async {
    platform.lastKnownPosition = _position(
      timestamp: DateTime.now().subtract(const Duration(minutes: 3)),
      accuracy: 10,
    );

    final result = await LocationService().getCurrentPosition(
      requestPermissionIfNeeded: true,
    );

    expect(result.status, LocationAccessStatus.unavailable);
  });

  test(
    'converts platform location failures to an unavailable result',
    () async {
      platform.positionError = PlatformException(
        code: 'location_error',
        message: 'Provider unavailable',
      );

      final result = await LocationService().getCurrentPosition(
        requestPermissionIfNeeded: true,
      );

      expect(result.status, LocationAccessStatus.unavailable);
    },
  );
}

Position _position({required DateTime timestamp, required double accuracy}) =>
    Position(
      longitude: 0,
      latitude: 0,
      timestamp: timestamp,
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 0,
      isMocked: false,
    );

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  LocationPermission requestedPermission = LocationPermission.whileInUse;
  int permissionRequestCount = 0;
  int positionRequestCount = 0;
  Position? lastKnownPosition;
  Object? positionError;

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
    if (positionError != null) {
      Error.throwWithStackTrace(positionError!, StackTrace.current);
    }
    throw TimeoutException('No test position available.');
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => lastKnownPosition;
}
