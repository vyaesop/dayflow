import 'package:dio/dio.dart';

/// A user-presentable API failure.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.data, this.network = false, String? code}) : _explicitCode = code;

  final String message;
  final int? statusCode;

  /// The JSON error body, for callers that need more than the message (a 409
  /// carries the current `item`).
  final Map<String, dynamic>? data;

  /// True when the request never got an answer (offline, DNS, timeout) —
  /// as opposed to the server rejecting it.
  final bool network;

  final String? _explicitCode;

  bool get isUnauthorized => statusCode == 401;

  /// Optimistic-concurrency rejection: someone else changed the record first.
  bool get isConflict => statusCode == 409;

  /// The server did not answer; the write can be queued and retried.
  bool get isNetworkError => network;

  /// The machine-readable `code` of the error body (`stale_version`, …).
  String? get code => _explicitCode ?? data?['code'] as String?;

  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final raw = data['message'];
        final message = raw is List ? raw.join('\n') : raw?.toString();
        if (message != null && message.isNotEmpty) {
          return ApiException(message, statusCode: error.response?.statusCode, data: data);
        }
      }
      final noAnswer = error.response == null;
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.sendTimeout =>
          ApiException('Connection timed out. Please try again.', network: noAnswer),
        DioExceptionType.connectionError => const ApiException("Can't reach Dayflow. Check your connection.", network: true),
        DioExceptionType.unknown when noAnswer => const ApiException("Can't reach Dayflow. Check your connection.", network: true),
        _ => ApiException('Something went wrong. Please try again.', statusCode: error.response?.statusCode),
      };
    }
    return const ApiException('Something went wrong. Please try again.');
  }

  @override
  String toString() => message;
}
