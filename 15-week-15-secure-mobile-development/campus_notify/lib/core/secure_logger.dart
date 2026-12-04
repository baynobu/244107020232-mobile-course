import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// Logger aman (Minggu 15 - redaksi log, OWASP M6).
///
/// - Hanya mencetak log pada build debug ([kDebugMode]).
/// - Selalu menyamarkan pola sensitif sebelum dicetak, sehingga kesalahan
///   developer yang tidak sengaja me-log token tetap tidak bocor.
class SecureLogger {
  SecureLogger._();

  static final List<(RegExp, String)> _rules = [
    // Header Authorization: "Bearer <token>"
    (
      RegExp(r'(Bearer\s+)[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
      r'$1[REDACTED]',
    ),
    // JWT (tiga segmen base64url dipisah titik)
    (
      RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+'),
      '[REDACTED_JWT]',
    ),
    // Google API key (pola AIza...)
    (RegExp(r'AIza[0-9A-Za-z\-_]{10,}'), '[REDACTED_API_KEY]'),
    // Parameter query/JSON sensitif: key=..., token: ..., password=...
    (
      RegExp(
        r'((?:api[_-]?key|key|token|access_token|refresh_token|password|secret)'
        r'''["']?\s*[:=]\s*["']?)[^\s&"',}]+''',
        caseSensitive: false,
      ),
      r'$1[REDACTED]',
    ),
    // Alamat email
    (
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
      '[REDACTED_EMAIL]',
    ),
  ];

  /// Menyamarkan seluruh pola sensitif pada [input].
  static String redact(String input) {
    var output = input;
    for (final (pattern, replacement) in _rules) {
      output = output.replaceAllMapped(pattern, (m) {
        return replacement.replaceAllMapped(
          RegExp(r'\$(\d)'),
          (g) => m.group(int.parse(g.group(1)!)) ?? '',
        );
      });
    }
    return output;
  }

  /// Log debug yang otomatis nonaktif pada build release/profile.
  static void debug(
    String message, {
    String name = 'app.debug',
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!kDebugMode) return;
    developer.log(
      redact(message),
      name: name,
      error: error != null ? redact(error.toString()) : null,
      stackTrace: stackTrace,
    );
  }
}
