import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parking_user_app/core/api_error_message.dart';

void main() {
  test('extracts a readable field error from a backend response', () {
    final options = RequestOptions(path: '/user/reservations/create/');
    final error = DioException(
      requestOptions: options,
      response: Response(
        requestOptions: options,
        statusCode: 400,
        data: {
          'reserved_until': ['Reservations must be at least 15 minutes long.'],
        },
      ),
    );

    expect(
      apiErrorMessage(error),
      'Reservations must be at least 15 minutes long.',
    );
  });

  test('returns null when a request has no backend response', () {
    final options = RequestOptions(path: '/user/parking/start/');
    final error = DioException(
      requestOptions: options,
      type: DioExceptionType.connectionTimeout,
    );

    expect(apiErrorMessage(error), isNull);
  });
}
