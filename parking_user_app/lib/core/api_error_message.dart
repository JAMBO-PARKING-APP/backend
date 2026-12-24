import 'package:dio/dio.dart';

String? apiErrorMessage(Object error) {
  if (error is! DioException) return null;

  final message = _messageFromPayload(error.response?.data);
  if (message == null) return null;
  return message.length <= 240 ? message : '${message.substring(0, 237)}...';
}

String? _messageFromPayload(dynamic payload) {
  if (payload is String) {
    final message = payload.trim();
    return message.isEmpty ? null : message;
  }

  if (payload is Map) {
    for (final key in const ['error', 'detail', 'message']) {
      final message = _messageFromPayload(payload[key]);
      if (message != null) return message;
    }
    for (final value in payload.values) {
      final message = _messageFromPayload(value);
      if (message != null) return message;
    }
  }

  if (payload is Iterable) {
    for (final value in payload) {
      final message = _messageFromPayload(value);
      if (message != null) return message;
    }
  }

  return null;
}
