import 'package:dio/dio.dart';

import 'api_utils.dart' show friendlyApiMessage;

/// Web-safe socket-error detection (avoids importing `dart:io`, which breaks
/// `flutter build web`). On web there is no `SocketException`, so this is false
/// and Dio's `connectionError` covers connectivity failures instead.
bool _isSocketError(Object? e) =>
    e != null && e.runtimeType.toString() == 'SocketException';

/// A user-facing error. Its [toString] returns [message] with no technical
/// prefix, so display sites that do `e.toString()` (or
/// `e.toString().replaceFirst('Exception: ', '')`) show a clean, friendly
/// message. The networking layer throws this so raw `Exception:`,
/// `DioException`, `SocketException`, URLs, status codes and JSON never reach
/// the UI. Backend 4xx messages are preserved verbatim (some call sites match
/// on them, e.g. 'active subscription' in setup_cubit).
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

// Friendly, channel-neutral fallbacks.
const String _noInternet =
    'No internet connection. Please check your network and try again.';
const String _slow = 'This is taking longer than usual. Please try again.';
const String _sessionExpired =
    'Your session has expired. Please sign in again.';
const String _forbidden = "You don't have permission to do that.";
const String _notFound = "We couldn't find what you were looking for.";
const String _conflict =
    'That conflicts with the current state. Please refresh and try again.';
const String _tooMany =
    "You're doing that too quickly. Please wait a moment and try again.";
const String _serverError =
    'Something went wrong on our end. Please try again shortly.';
const String _badRequest = 'Please check your details and try again.';
const String _generic = 'Something went wrong. Please try again.';

/// Converts ANY thrown error into a short, user-facing message. Safe to call on
/// [ApiException], [DioException], or arbitrary objects; never returns a raw
/// technical string.
String humanizeError(Object? error) {
  if (error == null) return _generic;

  if (error is ApiException) return error.message;

  if (error is DioException) return _humanizeDio(error);

  if (_isSocketError(error)) return _noInternet;

  // Some code paths rethrow a plain Exception whose text may already be a
  // friendly ApiException message, or may be technical. Strip prefixes and
  // reject anything that still looks technical.
  final cleaned = _stripTechnicalPrefixes(error.toString());
  if (cleaned.isEmpty || _looksTechnical(cleaned)) return _generic;
  return cleaned;
}

String _humanizeDio(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
      return _noInternet;
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return _slow;
    case DioExceptionType.cancel:
      // Neutral/silent — caller should generally not display this.
      return '';
    case DioExceptionType.badCertificate:
      return _generic;
    case DioExceptionType.badResponse:
      final code = e.response?.statusCode ?? 0;
      return messageForStatus(code, _backendMessage(e.response?.data));
    case DioExceptionType.unknown:
      if (_isSocketError(e.error)) return _noInternet;
      return _generic;
  }
}

/// Builds the friendly [ApiException] for a non-2xx [Response]. Used by the
/// `_ensureOk` / `ensureOk` helpers, which see 4xx as ordinary responses
/// (the Dio client's `validateStatus` lets <500 through).
ApiException apiExceptionFromResponse(Response res) {
  final code = res.statusCode ?? 0;
  return ApiException(
    messageForStatus(code, _backendMessage(res.data)),
    statusCode: code,
  );
}

/// Maps an HTTP status code (plus any backend `message`) to a friendly string.
/// Backend 4xx messages are preserved where they read as human text; only
/// validation-shaped noise (e.g. "[body.email] ...") is rewritten.
String messageForStatus(int code, String? backend) {
  switch (code) {
    case 400:
    case 422:
      final m = _polishBackend(backend, code);
      return m ?? _badRequest;
    case 401:
      return _sessionExpired;
    case 403:
      return _forbidden;
    case 404:
      return _polishBackend(backend, code) ?? _notFound;
    case 409:
      return _polishBackend(backend, code) ?? _conflict;
    case 429:
      return _tooMany;
    default:
      if (code >= 500) return _serverError;
      // Other 4xx: preserve a readable backend message, else generic.
      return _polishBackend(backend, code) ?? _generic;
  }
}

/// Returns a cleaned backend message, or null when there is none / it is
/// technical. Plain domain messages (e.g. 'active subscription',
/// 'Listing not found') are preserved verbatim; validation-shaped strings are
/// run through [friendlyApiMessage].
String? _polishBackend(String? backend, int code) {
  if (backend == null) return null;
  final raw = backend.trim();
  if (raw.isEmpty) return null;
  final lower = raw.toLowerCase();
  if (raw.contains('[body.') || lower.contains('expected string')) {
    return friendlyApiMessage(raw, code);
  }
  if (_looksTechnical(raw)) return null;
  return raw;
}

/// Extracts a NestJS-style `{ statusCode, message, error }` message. `message`
/// may be a string or an array of strings (joined with ", ").
String? _backendMessage(dynamic data) {
  if (data is Map) {
    final m = data['message'];
    if (m is List) {
      final joined =
          m.map((e) => e.toString()).where((s) => s.isNotEmpty).join(', ');
      return joined.isEmpty ? null : joined;
    }
    if (m != null) {
      final s = m.toString();
      return s.isEmpty ? null : s;
    }
  }
  return null;
}

String _stripTechnicalPrefixes(String input) {
  var s = input.trim();
  // Repeated "Exception: " / "_Exception: " wrappers.
  while (true) {
    final next = s.replaceFirst(RegExp(r'^_?[A-Za-z]*Exception:\s*'), '');
    if (next == s) break;
    s = next;
  }
  return s.trim();
}

/// Heuristic: does a string still look like technical/internal noise that must
/// never be shown to a user?
bool _looksTechnical(String msg) {
  final l = msg.toLowerCase();
  return l.contains('dioexception') ||
      l.contains('socketexception') ||
      l.contains('http://') ||
      l.contains('https://') ||
      l.contains('statuscode') ||
      l.contains('status code') ||
      l.contains('stack trace') ||
      l.contains('#0 ') ||
      l.contains('errno') ||
      l.contains('formatexception') ||
      l.contains('typeerror') ||
      l.contains('null check operator');
}
