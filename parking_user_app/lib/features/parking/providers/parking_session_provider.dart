import 'package:flutter/foundation.dart';
import 'package:parking_user_app/core/analytics_service.dart';
import 'package:parking_user_app/core/api_error_message.dart';
import 'package:parking_user_app/core/api_client.dart';
import 'package:parking_user_app/features/parking/models/parking_session_model.dart';

class ParkingSessionProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  List<ParkingSession> _sessions = const [];
  bool _isLoading = false;
  String? _errorMessage;

  List<ParkingSession> get sessions => _sessions;
  List<ParkingSession> get activeSessions =>
      _sessions.where((session) => session.status == 'active').toList();
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> fetchSessions() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final response = await _api.get('user/parking/sessions/');
      final dynamic payload = response.data;
      final List<dynamic> items;
      if (payload is List) {
        items = payload;
      } else if (payload is Map && payload['results'] is List) {
        items = payload['results'] as List<dynamic>;
      } else if (payload is Map && payload['sessions'] is List) {
        items = payload['sessions'] as List<dynamic>;
      } else {
        throw const FormatException(
          'The parking session response was invalid.',
        );
      }
      _sessions = items
          .whereType<Map>()
          .map((item) => ParkingSession.fromJson(item.cast<String, dynamic>()))
          .toList(growable: false);
    } catch (error) {
      _errorMessage = 'Unable to load parking sessions: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ParkingSession?> startSession({
    required String vehicleId,
    required String zoneId,
    required int durationMinutes,
    required double latitude,
    required double longitude,
    String? slotId,
  }) async {
    _errorMessage = null;
    notifyListeners();
    try {
      final data = <String, dynamic>{
        'vehicle_id': vehicleId,
        'zone_id': zoneId,
        'duration_hours': durationMinutes / 60,
        'payment_method': 'wallet',
        'latitude': latitude,
        'longitude': longitude,
      };
      if (slotId != null) data['slot_id'] = slotId;
      final response = await _api.post('user/parking/start/', data: data);
      final payload = response.data;
      if (payload is! Map || payload['session'] is! Map) {
        throw const FormatException('The parking start response was invalid.');
      }
      final startedSession = ParkingSession.fromJson(
        (payload['session'] as Map).cast<String, dynamic>(),
      );
      await fetchSessions();
      AnalyticsService.logEvent(
        name: 'parking_started',
        parameters: {
          'duration_minutes': durationMinutes,
          'payment_method': 'wallet',
          'success': true,
        },
      );
      return startedSession;
    } catch (error) {
      AnalyticsService.logEvent(
        name: 'parking_started',
        parameters: {
          'duration_minutes': durationMinutes,
          'payment_method': 'wallet',
          'success': false,
        },
      );
      _errorMessage = apiErrorMessage(error);
      notifyListeners();
      return null;
    }
  }

  Future<bool> endSession(String sessionId) async {
    try {
      final response = await _api.post(
        'user/parking/end/',
        data: {'session_id': sessionId},
      );
      final payload = response.data;
      if (payload is Map && payload['session'] is Map) {
        final endedSession = ParkingSession.fromJson(
          (payload['session'] as Map).cast<String, dynamic>(),
        );
        _replaceSession(endedSession);
      }
      await fetchSessions();
      AnalyticsService.logEvent(
        name: 'parking_ended',
        parameters: const {'success': true},
      );
      return true;
    } catch (error) {
      AnalyticsService.logEvent(
        name: 'parking_ended',
        parameters: const {'success': false},
      );
      _errorMessage = 'Unable to end parking: $error';
      notifyListeners();
      return false;
    }
  }

  Future<bool> emailReceipt(String sessionId, {String locale = 'en'}) async {
    try {
      await _api.post(
        'user/parking/sessions/$sessionId/receipt/',
        data: {'locale': locale == 'de' ? 'de' : 'en'},
      );
      return true;
    } catch (error) {
      _errorMessage = apiErrorMessage(error);
      notifyListeners();
      return false;
    }
  }

  Future<ParkingSession?> extendSession({
    required String sessionId,
    required int durationMinutes,
  }) async {
    try {
      final response = await _api.post(
        'user/parking/extend/',
        data: {
          'session_id': sessionId,
          'additional_hours': durationMinutes / 60,
        },
      );
      final payload = response.data;
      if (payload is! Map || payload['session'] is! Map) {
        throw const FormatException(
          'The parking extension response was invalid.',
        );
      }

      final extendedSession = ParkingSession.fromJson(
        (payload['session'] as Map).cast<String, dynamic>(),
      );
      var wasPresent = false;
      _sessions = _sessions
          .map((session) {
            if (session.id != extendedSession.id) return session;
            wasPresent = true;
            return extendedSession;
          })
          .toList(growable: true);
      if (!wasPresent) _sessions = [..._sessions, extendedSession];

      AnalyticsService.logEvent(
        name: 'parking_extended',
        parameters: {'duration_minutes': durationMinutes, 'success': true},
      );
      notifyListeners();
      return extendedSession;
    } catch (error) {
      AnalyticsService.logEvent(
        name: 'parking_extended',
        parameters: {'duration_minutes': durationMinutes, 'success': false},
      );
      _errorMessage = 'Unable to extend parking: $error';
      notifyListeners();
      return null;
    }
  }

  void _replaceSession(ParkingSession updated) {
    var wasPresent = false;
    _sessions = _sessions
        .map((session) {
          if (session.id != updated.id) return session;
          wasPresent = true;
          return updated;
        })
        .toList(growable: true);
    if (!wasPresent) _sessions = [..._sessions, updated];
    notifyListeners();
  }
}
