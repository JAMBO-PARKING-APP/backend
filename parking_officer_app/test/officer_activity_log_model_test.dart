import 'package:flutter_test/flutter_test.dart';
import 'package:parking_officer_app/features/enforcement/models/officer_activity_log_model.dart';

void main() {
  test('parses action and structured details from the officer log API', () {
    final log = OfficerActivityLog.fromJson({
      'id': 'log-1',
      'officer_name': 'Officer',
      'action': 'session_ended',
      'details': {'vehicle_plate': 'ABC123', 'session_ended': true},
      'latitude': '0.25',
      'longitude': '32.5',
      'created_at': '2026-12-24T12:30:00Z',
    });

    expect(log.action, 'session_ended');
    expect(log.details, 'vehicle plate: ABC123 · session ended: true');
    expect(log.createdAt, DateTime.parse('2026-12-24T12:30:00Z'));
  });

  test('rejects logs without a timestamp instead of hiding malformed data', () {
    expect(
      () => OfficerActivityLog.fromJson({'action': 'session_ended'}),
      throwsFormatException,
    );
  });
}
