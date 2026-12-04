import 'dart:io';

import 'package:campus_notify/ai/ai_service.dart';
import 'package:campus_notify/core/app_config.dart';
import 'package:campus_notify/core/secure_logger.dart';
import 'package:campus_notify/data/api_client.dart';
import 'package:campus_notify/data/auth_repository.dart';
import 'package:campus_notify/data/pinned_http.dart';
import 'package:campus_notify/data/token_store.dart';
import 'package:campus_notify/pages/widgets/token_display_tile.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _FakeTokenStore implements TokenStore {
  String? _access;
  String? _refresh;
  bool cleared = false;

  @override
  Future<void> save({required String access, required String refresh}) async {
    _access = access;
    _refresh = refresh;
  }

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
    cleared = true;
  }
}

class _FailingRefreshAuthRepository extends AuthRepository {
  @override
  Future<String> refresh(String refreshToken) async {
    throw Exception('Refresh token revoked');
  }
}

class _Fake401Adapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString('{"error":"unauthorized"}', 401);
  }

  @override
  void close({bool force = false}) {}
}

class _CapturingHttpClient extends http.BaseClient {
  http.BaseRequest? lastRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastRequest = request;
    final body =
        '{"candidates":[{"content":{"parts":[{"text":"Jawaban uji"}]}}]}';
    return http.StreamedResponse(
      Stream.value(body.codeUnits),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SEC-001: Gemini API Key tidak ditaruh di URL query string', () {
    test('buildApiUri tidak memuat parameter key=', () {
      final uri = AiService.buildApiUri('gemini-flash-latest');
      expect(uri.scheme, 'https');
      expect(uri.queryParameters.containsKey('key'), isFalse);
      expect(uri.toString(), isNot(contains('key=')));
    });

    test('ask() mengirim API key melalui header x-goog-api-key', () async {
      FlutterSecureStorage.setMockInitialValues({
        'ai_api_key': 'AIzaTestMockKey1234567890',
      });
      final client = _CapturingHttpClient();
      final service = AiService(client: client);

      final answer = await service.ask('Jadwal kuliah?');
      expect(answer, 'Jawaban uji');
      expect(client.lastRequest, isNotNull);
      expect(client.lastRequest!.url.toString(), isNot(contains('AIza')));
      expect(client.lastRequest!.url.query, isEmpty);
      expect(
        client.lastRequest!.headers['x-goog-api-key'],
        'AIzaTestMockKey1234567890',
      );
    });
  });

  group('SEC-002: SecureLogger menyamarkan data sensitif', () {
    test('menyamarkan Bearer token, JWT, API key, password, dan email', () {
      const raw =
          'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.sig123 '
          'url=https://api.test?key=AIzaSyDummyKey123456789 '
          'password=rahasia123 email=mhs@polinema.ac.id';
      final redacted = SecureLogger.redact(raw);

      expect(redacted, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      expect(redacted, isNot(contains('AIzaSyDummyKey123456789')));
      expect(redacted, isNot(contains('rahasia123')));
      expect(redacted, isNot(contains('mhs@polinema.ac.id')));
      expect(redacted, contains('[REDACTED'));
    });
  });

  group('SEC-005: Abstraksi TokenStore & penghapusan selektif saat logout', () {
    test('FakeTokenStore menyimpan dan menghapus token saat logout', () async {
      final store = _FakeTokenStore();
      await store.save(access: 'access-1', refresh: 'refresh-1');
      expect(await store.readAccess(), 'access-1');

      await store.clear();
      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
    });

    test(
      'SecureTokenStore.clear() hanya menghapus token sesi, bukan ai_api_key',
      () async {
        FlutterSecureStorage.setMockInitialValues({
          'ai_api_key': 'AIzaUserPersonalKey',
        });
        const storage = FlutterSecureStorage();
        final store = SecureTokenStore(storage: storage);

        await store.save(access: 'acc-123', refresh: 'ref-456');
        expect(await store.readAccess(), 'acc-123');
        expect(await store.readRefresh(), 'ref-456');

        await store.clear();
        expect(await store.readAccess(), isNull);
        expect(await store.readRefresh(), isNull);
        // Key non-sesi tidak ikut terhapus
        expect(await storage.read(key: 'ai_api_key'), 'AIzaUserPersonalKey');
      },
    );

    test('SecureTokenStore menolak token kosong (uji negatif)', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = SecureTokenStore();
      expect(() => store.save(access: '', refresh: 'ref'), throwsArgumentError);
      expect(() => store.save(access: 'acc', refresh: ''), throwsArgumentError);
    });

    test(
      'Uji negatif 401 + refresh gagal membersihkan store & memicu forceLogout',
      () async {
        final store = _FakeTokenStore();
        await store.save(access: 'expired-access', refresh: 'revoked-refresh');
        var forcedLogout = false;

        final dio = buildApiClient(
          store,
          _FailingRefreshAuthRepository(),
          onForceLogout: () => forcedLogout = true,
        )..httpClientAdapter = _Fake401Adapter();

        await expectLater(
          dio.get('/announcements'),
          throwsA(isA<DioException>()),
        );
        expect(store.cleared, isTrue);
        expect(await store.readAccess(), isNull);
        expect(forcedLogout, isTrue);
      },
    );
  });

  group('SEC-006: AppConfig validasi HTTPS-only untuk API_BASE_URL', () {
    test('menerima URL HTTPS yang valid dan menghapus trailing slash', () {
      expect(
        AppConfig.validateBaseUrl('https://api.kampus.ac.id/'),
        'https://api.kampus.ac.id',
      );
    });

    test('menolak URL HTTP cleartext (uji negatif)', () {
      expect(
        () => AppConfig.validateBaseUrl('http://api.kampus.ac.id'),
        throwsArgumentError,
      );
    });

    test('menolak URL yang menanamkan kredensial userinfo (uji negatif)', () {
      expect(
        () => AppConfig.validateBaseUrl('https://user:pass@api.kampus.ac.id'),
        throwsArgumentError,
      );
    });

    test('menolak URL kosong/tidak valid (uji negatif)', () {
      expect(() => AppConfig.validateBaseUrl(''), throwsArgumentError);
      expect(() => AppConfig.validateBaseUrl('not a url'), throwsArgumentError);
    });
  });

  group(
    'SEC-007: TokenDisplayTile tidak lagi menyediakan tombol clipboard',
    () {
      testWidgets('tidak merender IconButton copy', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: TokenDisplayTile(
                label: 'Access Token (Masked):',
                value: 'mock-ac***c.id',
              ),
            ),
          ),
        );

        expect(find.text('Access Token (Masked):'), findsOneWidget);
        expect(find.text('mock-ac***c.id'), findsOneWidget);
        expect(find.byIcon(Icons.copy), findsNothing);
      });
    },
  );

  group('Certificate pinning helper (OWASP M5)', () {
    test(
      'buildPinnedDio menolak byte sertifikat tidak valid (uji negatif)',
      () {
        expect(
          () => buildPinnedDio(<int>[1, 2, 3]),
          throwsA(isA<TlsException>()),
        );
      },
    );
  });
}
