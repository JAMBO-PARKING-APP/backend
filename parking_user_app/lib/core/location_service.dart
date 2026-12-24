import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:parking_user_app/core/api_client.dart';

enum LocationAccessStatus {
  available,
  servicesDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class CurrentLocationResult {
  const CurrentLocationResult({required this.status, this.position});

  final LocationAccessStatus status;
  final Position? position;

  bool get isAvailable =>
      status == LocationAccessStatus.available && position != null;
}

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  final ApiClient _apiClient = ApiClient();
  StreamSubscription<Position>? _positionStreamSubscription;
  DateTime? _lastUpdateTime;
  static Position? currentPosition;

  static const int _updateIntervalSeconds = 60;
  static const int _distanceFilterMeters = 30;

  Future<void> startTracking() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint('Location services are disabled.');
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      debugPrint('Location permissions are denied; location tracking skipped.');
      return;
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('Location permissions are permanently denied.');
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition();
      await _sendLocationUpdate(position);
    } catch (e) {
      debugPrint('Error getting initial location: $e');
    }

    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: _distanceFilterMeters,
    );

    _positionStreamSubscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (Position position) {
            _handlePositionUpdate(position);
          },
        );
  }

  void _handlePositionUpdate(Position position) {
    final now = DateTime.now();
    if (_lastUpdateTime != null &&
        now.difference(_lastUpdateTime!).inSeconds < _updateIntervalSeconds) {
      return;
    }

    _sendLocationUpdate(position);
    _lastUpdateTime = now;
    currentPosition = position;
  }

  Future<void> _sendLocationUpdate(Position position) async {
    try {
      await _apiClient.post(
        'user/location/',
        data: {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy': position.accuracy,
        },
      );
      debugPrint(
        '[User] Location updated: ${position.latitude}, ${position.longitude}',
      );
    } catch (e) {
      debugPrint('[User] Failed to send location update: $e');
    }
  }

  Future<CurrentLocationResult> getCurrentPosition({
    bool requestPermissionIfNeeded = false,
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const CurrentLocationResult(
          status: LocationAccessStatus.servicesDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        if (!requestPermissionIfNeeded) {
          return const CurrentLocationResult(
            status: LocationAccessStatus.permissionDenied,
          );
        }
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        return const CurrentLocationResult(
          status: LocationAccessStatus.permissionDeniedForever,
        );
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const CurrentLocationResult(
          status: LocationAccessStatus.permissionDenied,
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      );
      currentPosition = pos;
      return CurrentLocationResult(
        status: LocationAccessStatus.available,
        position: pos,
      );
    } on PermissionDeniedException catch (error) {
      debugPrint('Location permission was denied by the platform: $error');
      return const CurrentLocationResult(
        status: LocationAccessStatus.permissionDenied,
      );
    } on TimeoutException catch (error) {
      debugPrint('Timed out getting current location: $error');
      final recentPosition = await _recentLastKnownPosition();
      if (recentPosition != null) {
        currentPosition = recentPosition;
        return CurrentLocationResult(
          status: LocationAccessStatus.available,
          position: recentPosition,
        );
      }
      return const CurrentLocationResult(
        status: LocationAccessStatus.unavailable,
      );
    } on LocationServiceDisabledException catch (error) {
      debugPrint('Location services became disabled: $error');
      return const CurrentLocationResult(
        status: LocationAccessStatus.servicesDisabled,
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to get current location: $error\n$stackTrace');
      return const CurrentLocationResult(
        status: LocationAccessStatus.unavailable,
      );
    }
  }

  Future<Position?> _recentLastKnownPosition() async {
    try {
      final position = await Geolocator.getLastKnownPosition();
      if (position == null || position.accuracy > 75) return null;

      final age = DateTime.now().difference(position.timestamp);
      if (age.isNegative || age > const Duration(minutes: 2)) return null;
      return position;
    } catch (error, stackTrace) {
      debugPrint('Unable to read the last known location: $error\n$stackTrace');
      return null;
    }
  }

  void stopTracking() {
    _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;
  }
}
