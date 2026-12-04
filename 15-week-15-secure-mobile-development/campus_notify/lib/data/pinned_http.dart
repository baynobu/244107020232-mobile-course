import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// Certificate pinning berbasis CA (Minggu 15 - OWASP M5).
///
/// [pinnedCaBytes] berisi sertifikat CA (PEM/DER) milik backend sendiri.
/// Hanya CA tersebut yang dipercaya; trusted roots sistem dimatikan.
///
/// CATATAN: belum di-wire ke [buildApiClient] karena project ini belum
/// memiliki backend produksi sendiri (lihat RISK-03 di docs/risk-register.md).
Dio buildPinnedDio(List<int> pinnedCaBytes, {BaseOptions? options}) {
  final context = SecurityContext(withTrustedRoots: false)
    ..setTrustedCertificatesBytes(pinnedCaBytes);
  return Dio(options)
    ..httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => createPinnedHttpClient(context),
    );
}

/// [HttpClient] yang SELALU menolak sertifikat yang gagal validasi.
/// `badCertificateCallback` yang mengembalikan `true` membatalkan manfaat TLS.
HttpClient createPinnedHttpClient(SecurityContext context) {
  final client = HttpClient(context: context);
  client.badCertificateCallback = rejectBadCertificate;
  return client;
}

/// Kebijakan eksplisit: sertifikat tidak dikenal ditolak, bukan diterima
/// dengan peringatan.
bool rejectBadCertificate(X509Certificate cert, String host, int port) => false;
