import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraksi penyimpanan token sesi (Minggu 15 - desain yang dapat diuji).
///
/// Kode aplikasi bergantung pada interface ini, bukan langsung pada
/// [FlutterSecureStorage], sehingga test dapat memakai implementasi palsu.
abstract interface class TokenStore {
  Future<void> save({required String access, required String refresh});
  Future<String?> readAccess();
  Future<String?> readRefresh();

  /// Menghapus HANYA token sesi milik pengguna yang sedang login.
  Future<void> clear();
}

/// Implementasi produksi yang memakai Android Keystore / iOS Keychain
/// melalui `flutter_secure_storage`.
class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const accessKey = 'access_token';
  static const refreshKey = 'refresh_token';

  @override
  Future<void> save({required String access, required String refresh}) async {
    if (access.isEmpty || refresh.isEmpty) {
      throw ArgumentError('Token sesi tidak boleh kosong.');
    }
    await _storage.write(key: accessKey, value: access);
    await _storage.write(key: refreshKey, value: refresh);
  }

  @override
  Future<String?> readAccess() => _storage.read(key: accessKey);

  @override
  Future<String?> readRefresh() => _storage.read(key: refreshKey);

  /// SEC-005: sebelumnya memakai `deleteAll()` sehingga logout ikut menghapus
  /// data lain di secure storage (mis. API key AI milik pengguna). Sekarang
  /// hanya key sesi yang dihapus secara eksplisit.
  @override
  Future<void> clear() async {
    await _storage.delete(key: accessKey);
    await _storage.delete(key: refreshKey);
  }
}
