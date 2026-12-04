/// Konfigurasi aplikasi per environment (Minggu 15 - manajemen konfigurasi).
///
/// Nilai diberikan saat build melalui `--dart-define`, contoh:
/// ```
/// flutter run --dart-define=API_BASE_URL=https://staging.example.ac.id
/// ```
/// PENTING: nilai `--dart-define` ikut terkompilasi ke binary dan dapat
/// diekstrak. Jangan pernah menaruh API key rahasia di sini.
class AppConfig {
  AppConfig._();

  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://example-campus-api.test',
  );

  /// Base URL API yang sudah divalidasi (wajib HTTPS).
  static final String apiBaseUrl = validateBaseUrl(_rawApiBaseUrl);

  /// Menolak URL non-HTTPS agar konfigurasi build yang salah tidak diam-diam
  /// mengirim token lewat cleartext (OWASP M5 - Insecure Communication).
  static String validateBaseUrl(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      throw ArgumentError.value(raw, 'API_BASE_URL', 'URL tidak valid');
    }
    if (uri.scheme != 'https') {
      throw ArgumentError.value(
        raw,
        'API_BASE_URL',
        'Hanya HTTPS yang diizinkan',
      );
    }
    if (uri.userInfo.isNotEmpty) {
      throw ArgumentError.value(
        raw,
        'API_BASE_URL',
        'Kredensial tidak boleh ditanam di URL',
      );
    }
    return uri.toString().replaceAll(RegExp(r'/+$'), '');
  }
}
