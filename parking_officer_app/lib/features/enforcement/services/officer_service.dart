import 'package:dio/dio.dart';
import 'package:parking_officer_app/core/api_client.dart';
import 'package:parking_officer_app/features/enforcement/models/officer_activity_log_model.dart';
import 'package:parking_officer_app/features/enforcement/models/officer_status_model.dart';
import 'package:parking_officer_app/features/enforcement/models/qr_scan_model.dart';

class OfficerService {
  final ApiClient _apiClient = ApiClient();

  Future<Map<String, dynamic>> toggleOnlineStatus(
    bool goOnline, {
    double? latitude,
    double? longitude,
  }) async {
    try {
      final response = await _apiClient.post(
        'officer/status/toggle/',
        data: {
          'is_online': goOnline,
          'latitude': latitude,
          'longitude': longitude,
        },
      );

      if (response.statusCode == 200) {
        final statusData = response.data['status'];
        return {
          'success': true,
          'status': OfficerStatus.fromJson(statusData),
          'message': response.data['message'],
        };
      }
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data['error'] ?? 'Failed to toggle status',
      };
    }
    return {'success': false, 'message': 'Unknown error'};
  }

  Future<Map<String, dynamic>> getOfficerStatus() async {
    try {
      final response = await _apiClient.get('officer/status/');

      if (response.statusCode == 200) {
        return {
          'success': true,
          'status': OfficerStatus.fromJson(response.data),
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Failed to get officer status'};
    }
    return {'success': false, 'message': 'Unknown error'};
  }

  Future<List<QRCodeScan>> getQRScans() async {
    final response = await _apiClient.get('officer/scans/');
    return _responseItems(
      response,
      'scans',
    ).map(QRCodeScan.fromJson).toList(growable: false);
  }

  Future<List<OfficerActivityLog>> getActivityLogs() async {
    final response = await _apiClient.get('officer/logs/');
    return _responseItems(
      response,
      'logs',
    ).map(OfficerActivityLog.fromJson).toList(growable: false);
  }

  List<Map<String, dynamic>> _responseItems(Response response, String key) {
    final statusCode = response.statusCode;
    if (statusCode == null || statusCode < 200 || statusCode >= 300) {
      final payload = response.data;
      final message = payload is Map
          ? payload['error'] ?? payload['detail'] ?? payload['message']
          : null;
      throw OfficerApiException(
        message?.toString() ?? 'Request failed (HTTP $statusCode).',
      );
    }

    final payload = response.data;
    final items = payload is List
        ? payload
        : payload is Map
        ? payload['results'] ?? payload[key]
        : null;
    if (items is! List) {
      throw FormatException('The officer $key response was not a list.');
    }
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> scanQRCode(
    String sessionId,
    String qrData, {
    bool endSession = false,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final response = await _apiClient.post(
        'officer/qr-scan/',
        data: {
          'session_id': sessionId,
          'qr_data': qrData,
          'end_session': endSession,
          'latitude': latitude,
          'longitude': longitude,
        },
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': response.data,
          'message': response.data['message'],
        };
      }
      return {'success': false, 'message': _responseError(response)};
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data['error'] ?? 'Scan failed',
      };
    }
  }

  String _responseError(Response response) {
    final payload = response.data;
    final message = payload is Map
        ? payload['error'] ?? payload['detail'] ?? payload['message']
        : null;
    return message?.toString() ??
        'Request failed (HTTP ${response.statusCode ?? 'unknown'}).';
  }
}

class OfficerApiException implements Exception {
  const OfficerApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
