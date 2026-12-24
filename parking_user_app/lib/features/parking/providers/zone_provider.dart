import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:parking_user_app/core/location_service.dart';
import 'package:parking_user_app/features/parking/models/zone_model.dart';
import 'package:parking_user_app/features/parking/models/parking_session_model.dart';
import 'package:parking_user_app/features/parking/services/zone_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class ZoneProvider with ChangeNotifier {
  final ZoneService _zoneService = ZoneService();

  List<Zone> _zones = [];
  List<Zone>? _searchResults;
  bool _isLoading = false;
  bool _isSearching = false;
  String? _errorMessage;
  String? _searchErrorMessage;

  Zone? _selectedZone;
  Position? _userPosition;
  // Compatibility: some copied officer widgets still reference this.
  // User app currently doesn't show active sessions from this provider.
  List<ParkingSession> _activeSessions = [];

  List<Zone> get zones => _zones;
  List<Zone>? get searchResults => _searchResults;
  bool get isLoading => _isLoading;
  bool get isSearching => _isSearching;
  String? get searchErrorMessage => _searchErrorMessage;
  Zone? get selectedZone => _selectedZone;
  List<ParkingSession> get activeSessions => _activeSessions;
  String? get errorMessage => _errorMessage;
  LatLng? get userLocation => _userPosition == null
      ? null
      : LatLng(_userPosition!.latitude, _userPosition!.longitude);

  Future<void> fetchZones() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final fetched = await _zoneService.getZones();
      final location = await LocationService().getCurrentPosition();
      final pos = location.position;
      if (location.isAvailable && pos != null) {
        _userPosition = pos;
        _zones = _sortByDistance(fetched, pos);
      } else {
        _zones = fetched;
      }
    } catch (error) {
      debugPrint('Failed to load parking zones: $error');
      _errorMessage = 'Unable to load parking zones: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<Zone>> searchZones(String query) async {
    _isSearching = true;
    _searchErrorMessage = null;
    notifyListeners();
    try {
      _searchResults = await _zoneService.searchZones(query);
      return _searchResults!;
    } catch (error) {
      debugPrint('Failed to search parking zones: $error');
      _searchErrorMessage = 'Unable to search parking zones: $error';
      rethrow;
    } finally {
      _isSearching = false;
      notifyListeners();
    }
  }

  void clearSearch() {
    _searchResults = null;
    _searchErrorMessage = null;
    notifyListeners();
  }

  Future<LocationAccessStatus> locateNearbyZones() async {
    final location = await LocationService().getCurrentPosition(
      requestPermissionIfNeeded: true,
    );
    if (!location.isAvailable || location.position == null) {
      return location.status;
    }
    _userPosition = location.position;
    _zones = _sortByDistance(_zones, location.position!);
    notifyListeners();
    return LocationAccessStatus.available;
  }

  Future<void> selectZone(String zoneId) async {
    final match = _zones.where((z) => z.id == zoneId).toList();
    _selectedZone = match.isNotEmpty ? match.first : null;
    _activeSessions = [];
    notifyListeners();
  }

  // Compatibility shim for copied officer code.
  Future<Map<String, dynamic>?> searchVehicle(String plate) async {
    return null;
  }

  double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.pow(math.sin(dLon / 2), 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  List<Zone> _sortByDistance(List<Zone> zones, Position position) {
    final measured = zones.map((zone) {
      final validCoordinates =
          zone.latitude.abs() <= 90 &&
          zone.longitude.abs() <= 180 &&
          (zone.latitude != 0 || zone.longitude != 0);
      return zone.copyWith(
        distanceKm: validCoordinates
            ? _haversineKm(
                position.latitude,
                position.longitude,
                zone.latitude,
                zone.longitude,
              )
            : null,
      );
    }).toList();
    measured.sort(
      (a, b) => (a.distanceKm ?? double.infinity).compareTo(
        b.distanceKm ?? double.infinity,
      ),
    );
    return measured;
  }

  double _degToRad(double deg) => deg * (math.pi / 180.0);
}
