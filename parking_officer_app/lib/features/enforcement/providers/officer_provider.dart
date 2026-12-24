import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:parking_officer_app/features/enforcement/models/officer_activity_log_model.dart';
import 'package:parking_officer_app/features/enforcement/models/officer_status_model.dart';
import 'package:parking_officer_app/features/enforcement/models/qr_scan_model.dart';
import 'package:parking_officer_app/features/enforcement/services/officer_service.dart';

class OfficerProvider with ChangeNotifier {
  final OfficerService _officerService = OfficerService();

  OfficerStatus? _officerStatus;
  List<QRCodeScan> _qrScans = [];
  List<OfficerActivityLog> _activityLogs = [];
  bool _isLoading = false;
  bool _isLoadingQRScans = false;
  bool _isLoadingActivityLogs = false;
  String? _errorMessage;
  String? _qrScansError;
  String? _activityLogsError;
  int _dailyScans = 0;
  int _dailyViolations = 0;

  OfficerStatus? get officerStatus => _officerStatus;
  List<QRCodeScan> get qrScans => _qrScans;
  List<OfficerActivityLog> get activityLogs => _activityLogs;
  bool get isLoading => _isLoading;
  bool get isLoadingQRScans => _isLoadingQRScans;
  bool get isLoadingActivityLogs => _isLoadingActivityLogs;
  bool get isOnline => _officerStatus?.isOnline ?? false;
  String? get errorMessage => _errorMessage;
  String? get qrScansError => _qrScansError;
  String? get activityLogsError => _activityLogsError;
  int get dailyScans => _dailyScans;
  int get dailyViolations => _dailyViolations;

  Future<bool> toggleOnlineStatus(
    bool goOnline, {
    double? latitude,
    double? longitude,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _officerService.toggleOnlineStatus(
        goOnline,
        latitude: latitude,
        longitude: longitude,
      );

      if (result['success']) {
        _officerStatus = result['status'];
        notifyListeners();
        return true;
      } else {
        _errorMessage = result['message'];
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('Error toggling online status: $e');
      _errorMessage = 'An unexpected error occurred. Please try again.';
      notifyListeners();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchOfficerStatus() async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _officerService.getOfficerStatus();
      if (result['success']) {
        _officerStatus = result['status'];
      }
    } catch (e) {
      debugPrint('Error fetching officer status: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchQRScans() async {
    _isLoadingQRScans = true;
    _qrScansError = null;
    notifyListeners();

    try {
      final scans = await _officerService.getQRScans();
      _qrScans = scans;
      _updateDailyStats();
    } catch (e) {
      _qrScansError = _readableError(e);
      debugPrint('Error fetching QR scans: $e');
    } finally {
      _isLoadingQRScans = false;
      notifyListeners();
    }
  }

  Future<void> fetchActivityLogs() async {
    _isLoadingActivityLogs = true;
    _activityLogsError = null;
    notifyListeners();

    try {
      final logs = await _officerService.getActivityLogs();
      _activityLogs = logs;
    } catch (e) {
      _activityLogsError = _readableError(e);
      debugPrint('Error fetching activity logs: $e');
    } finally {
      _isLoadingActivityLogs = false;
      notifyListeners();
    }
  }

  void _updateDailyStats() {
    final now = DateTime.now();
    final todayLogs = _qrScans.where((log) {
      final date = log.createdAt;
      return date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
    }).toList();

    _dailyScans = todayLogs.where((log) => log.scanStatus == 'valid').length;
  }

  String _readableError(Object error) {
    if (error is DioException) {
      final payload = error.response?.data;
      if (payload is Map) {
        final message =
            payload['error'] ?? payload['detail'] ?? payload['message'];
        if (message != null) return message.toString();
      }
      final statusCode = error.response?.statusCode;
      if (statusCode != null) return 'Request failed (HTTP $statusCode).';
      return error.message ?? 'Network request failed.';
    }
    return error.toString();
  }

  void incrementDailyViolations() {
    _dailyViolations++;
    notifyListeners();
  }

  Future<Map<String, dynamic>> scanQRCode(
    String sessionId,
    String qrData, {
    bool endSession = false,
    double? latitude,
    double? longitude,
  }) async {
    _isLoading = true;
    notifyListeners();

    final result = await _officerService.scanQRCode(
      sessionId,
      qrData,
      endSession: endSession,
      latitude: latitude,
      longitude: longitude,
    );

    _isLoading = false;
    notifyListeners();
    return result;
  }

  Future<void> refreshAllData() async {
    await Future.wait([
      fetchOfficerStatus(),
      fetchQRScans(),
      fetchActivityLogs(),
    ]);
  }
}
