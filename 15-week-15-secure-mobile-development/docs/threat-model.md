# Threat Model — Campus Notify (Minggu 15)

| Atribut | Informasi |
|:---|:---|
| **Aplikasi** | `campus_notify` (v1.5.0+15) |
| **Mahasiswa** | ABDUL RAHMAN HANIF DARMAWAN (244107020232 / TI-3G / Presensi 01) |
| **Kerangka Acuan** | OWASP Mobile Top 10 (2024), OWASP MASVS, UU No. 27 Tahun 2022 (UU PDP) |
| **Ruang Lingkup** | Aplikasi klien Flutter (Android), penyimpanan lokal, konfigurasi build/manifest, komunikasi HTTP/TLS, layanan AI Gemini, serta integrasi Firebase (FCM, Crashlytics, Analytics) |

---

## 1. Empat Pertanyaan Dasar Threat Modeling

1. **Apa yang dilindungi (Aset Kritis)?**
   - Token sesi autentikasi (`access_token`, `refresh_token`) di penyimpanan aman perangkat.
   - Kunci API Google Gemini (`ai_api_key`) milik pengguna yang dimasukkan pada fitur Asisten AI.
   - Data pribadi & konten percakapan pengguna (email login, pertanyaan chat AI, FCM registration token).
   - Integritas biner aplikasi dan reputasi layanan informasi kampus (pengumuman resmi).
2. **Siapa yang berpotensi menyerang (Threat Actors)?**
   - **Penyerang jaringan publik (MITM):** menyadap lalu lintas di Wi-Fi kampus/publik melalui proxy atau sertifikat palsu.
   - **Pihak dengan akses fisik / perangkat di-root:** mengekstrak backup Android (`adb backup`), membaca `shared_prefs`, atau memantau clipboard/logcat.
   - **Penyerang pasif repositori / reverse engineer:** memindai riwayat Git untuk secret/keystore atau membongkar APK release untuk mengekstrak endpoint dan logika klien.
   - **Aplikasi berbahaya lain di perangkat:** membaca clipboard sistem atau memanfaatkan komponen Android yang terekspor.
3. **Bagaimana serangan dapat terjadi (Attack Vectors)?**
   - Kebocoran API key melalui URL query string (`?key=...`) yang tercatat di proxy/log jaringan/exception.
   - Ekstraksi data aplikasi melalui Android Auto Backup / `adb backup` karena `allowBackup` tidak dinonaktifkan.
   - Serangan downgrade HTTP / MITM karena `usesCleartextTraffic` dan `networkSecurityConfig` tidak dikunci secara eksplisit.
   - Kebocoran token/PII melalui `developer.log()` pada build release atau penyalinan token ke clipboard sistem.
   - Komit tidak sengaja atas file `key.properties`, `.jks`, atau `.env` ke Git.
4. **Kontrol apa yang sudah ada dan apa yang perlu ditambahkan?**
   - **Sudah ada sebelum Minggu 15:** `flutter_secure_storage` untuk token & AI key, `maskToken()`, sanitasi parameter PII di `TelemetryService`, dan mekanisme refresh token 1x pada HTTP 401.
   - **Ditambahkan pada Minggu 15:** pemindahan API key Gemini ke header `x-goog-api-key`, `SecureLogger` (debug-only + regex redaction), `AndroidManifest.xml` hardening (`allowBackup="false"`, `usesCleartextTraffic="false"`, `network_security_config.xml`, `data_extraction_rules.xml`), R8/ProGuard + dukungan `key.properties` di `build.gradle.kts`, abstraksi `TokenStore` + selective `delete()`, validasi HTTPS-only di `AppConfig` (`--dart-define`), penghapusan tombol clipboard pada `TokenDisplayTile`, serta helper certificate pinning (`buildPinnedDio`).

---

## 2. Diagram Aliran Data & Batas Kepercayaan (*Trust Boundaries*)

```mermaid
flowchart LR
    subgraph Device["Perangkat Pengguna (Untrusted Client Environment)"]
        UI["Flutter UI\n(Login, Home, Chat AI)"]
        Store["SecureTokenStore\n(Android Keystore / Keychain)"]
        Log["SecureLogger\n(kDebugMode + Redaction)"]
        Net["Dio / http Client\n(HTTPS-only, Header Auth)"]
    end

    subgraph External["Layanan Eksternal (Over TLS)"]
        API["Campus API Backend\n(API_BASE_URL via --dart-define)"]
        Gemini["Google Gemini API\n(Header: x-goog-api-key)"]
        Firebase["Firebase\n(FCM, Crashlytics, Analytics)"]
    end

    UI --> Store
    UI --> Log
    UI --> Net
    Net -- "HTTPS + Bearer Token" --> API
    Net -- "HTTPS + x-goog-api-key" --> Gemini
    UI -- "Sanitized Events / Crashes" --> Firebase
```

---

## 3. Matriks Aset, Ancaman, Kontrol, dan Tingkat Risiko Awal

| ID Aset | Aset & Klasifikasi Data | Ancaman Utama | Pemetaan OWASP 2024 | Kontrol Awal (Sebelum W15) | Tingkat Risiko Awal | Kontrol Hardening (Minggu 15) |
|:---|:---|:---|:---:|:---|:---:|:---|
| **AST-01** | **Gemini API Key (`ai_api_key`)** *(Terbatas)* | Bocor melalui URL query string `?key=...` di log proxy/network/exception | **M1**, **M5** | Disimpan di `flutter_secure_storage`, tetapi dikirim lewat query parameter URL | **Tinggi** | Dipindah ke header `x-goog-api-key` (`AiService.buildApiUri` & `buildHeaders`) — **SEC-001** |
| **AST-02** | **Access & Refresh Token** *(Terbatas)* | Pencurian sesi lewat Android backup, logcat release, clipboard, atau salah hapus saat logout | **M1**, **M6**, **M8**, **M9** | Disimpan di `flutter_secure_storage`, tetapi `allowBackup` default aktif, log tidak difilter `kDebugMode`, clipboard aktif, `clear()` pakai `deleteAll()` | **Tinggi** | `allowBackup="false"` + `data_extraction_rules.xml`, `SecureLogger`, hapus clipboard di `TokenDisplayTile`, selective `delete()` di `SecureTokenStore` — **SEC-002, SEC-003, SEC-005, SEC-007** |
| **AST-03** | **Lalu Lintas API & Kredensial Transit** *(Konfidensial)* | MITM / cleartext HTTP downgrade / konfigurasi URL salah saat build | **M5**, **M8** | Hardcoded `https://example-campus-api.test`, tanpa `network_security_config`, tanpa validasi skema URL | **Tinggi** | `usesCleartextTraffic="false"`, `network_security_config.xml` (tolak user CA di release), `AppConfig.validateBaseUrl()` wajib HTTPS, helper `buildPinnedDio()` — **SEC-003, SEC-006** |
| **AST-04** | **Signing Keystore & Secrets Build** *(Terbatas)* | Build release ditandatangani debug key; risiko keystore/env ter-commit ke Git | **M1**, **M7**, **M8** | `build.gradle.kts` selalu memakai `debug` signing tanpa R8 minify; `.gitignore` belum eksplisit menutup `.env` & `key.properties` di root proyek | **Tinggi** | Baca `android/key.properties` di `build.gradle.kts`, aktifkan `isMinifyEnabled`/`isShrinkResources`, perketat `.gitignore`, tambah `.example` — **SEC-004** |
| **AST-05** | **Data Pribadi Pengguna (Email, Chat, FCM Token)** *(Konfidensial)* | Kebocoran PII ke log debug, Crashlytics, atau Analytics | **M6** | `TelemetryService.sanitizeParameters()` sudah ada, tetapi `developer.log` tetap aktif di release | **Sedang** | Seluruh `developer.log` di `main.dart` dan `telemetry_service.dart` diganti `SecureLogger.debug()` (nonaktif di release + regex redaction) — **SEC-002** |
| **AST-06** | **Biner APK/AAB & Dependensi** *(Internal)* | Reverse engineering simbol Dart & kerentanan paket pihak ketiga usang | **M2**, **M7** | Belum ada flag `--obfuscate --split-debug-info` dan belum ada audit `flutter pub outdated` | **Sedang** | Verifikasi build release dengan `--obfuscate --split-debug-info=build/symbols` + audit dependensi `flutter pub outdated` |
