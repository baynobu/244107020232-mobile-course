# Minggu 15 — Secure Mobile Development

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![OWASP Mobile Top 10](https://img.shields.io/badge/OWASP-Mobile%20Top%2010%20(2024)-000000?logo=owasp)](https://owasp.org/www-project-mobile-top-10/)
[![Tests](https://img.shields.io/badge/Tests-79%20Passed-2EA44F)](#hasil-verifikasi-lokal-nyata)
[![Analyze](https://img.shields.io/badge/Analyze-0%20Issues-2EA44F)](#hasil-verifikasi-lokal-nyata)

---

## Identitas Mahasiswa

| Atribut | Informasi |
|:---|:---|
| **Nama** | ABDUL RAHMAN HANIF DARMAWAN |
| **NIM** | 244107020232 |
| **Kelas / Presensi** | TI-3G / 01 |
| **Mata Kuliah** | Pemrograman Mobile |
| **Proyek** | `campus_notify` (v1.5.0+15) |

---

## 1. Tujuan & Ruang Lingkup

Praktikum Minggu 15 menerapkan prinsip **Secure Mobile Development** secara end-to-end pada aplikasi `campus_notify` dengan mengacu pada **OWASP Mobile Top 10 (2024)**, **OWASP MASVS**, dan **UU No. 27 Tahun 2022 (UU PDP)**.

Ruang lingkup pengerjaan mencakup:
1. **Threat Modeling** — identifikasi aset kritis, ancaman, *trust boundary*, dan tingkat risiko awal ([docs/threat-model.md](docs/threat-model.md)).
2. **Audit & Hardening Nyata pada Kode & Konfigurasi** — penerapan 7 perbaikan keamanan (`SEC-001` s.d. `SEC-007`) pada kode Dart, `AndroidManifest.xml`, `build.gradle.kts`, dan `.gitignore` ([docs/security-review.md](docs/security-review.md)).
3. **Verifikasi Otomatis & Audit Dependensi** — penambahan 13 unit/widget test keamanan (termasuk *negative tests*), static scan indikator sensitif, serta `flutter pub outdated`.
4. **AI Prompt Challenge, Verification Checklist & Mini Project Review** — terdokumentasi di [docs/security-review.md](docs/security-review.md).
5. **Pengelolaan Risiko Sisa (*Risk Register*)** — pencatatan risiko yang diterima sementara beserta syarat eskalasinya ([docs/risk-register.md](docs/risk-register.md)).

---

## 2. Struktur Folder Minggu 15

```text
15-week-15-secure-mobile-development/
├── README.md                        # Ringkasan pengerjaan, hasil verifikasi nyata, & refleksi
├── docs/
│   ├── threat-model.md              # Aset kritis, DFD trust boundary, ancaman, & risiko awal
│   ├── security-review.md           # Temuan SEC-001..SEC-007, AI challenge, & mini project review
│   └── risk-register.md             # Risiko sisa (RISK-01..RISK-06) & syarat eskalasi rilis
├── screenshots/
│   └── README.md                    # Daftar bukti tangkapan layar nyata yang diambil mahasiswa
└── campus_notify/                   # Proyek Flutter ter-hardening (v1.5.0+15)
```

---

## 3. Ringkasan 7 Perbaikan Hardening (`SEC-001` s.d. `SEC-007`)

| ID | Fokus Hardening | OWASP | Berkas yang Diubah / Ditambahkan |
|:---|:---|:---:|:---|
| **SEC-001** | Memindahkan Gemini API key dari query string `?key=...` ke header `x-goog-api-key` | M1 / M5 | `lib/ai/ai_service.dart`, `test/ai_service_test.dart` |
| **SEC-002** | Membatasi seluruh `developer.log()` hanya di `kDebugMode` + redaksi otomatis Bearer/JWT/API key/password/email | M6 / M8 | `lib/core/secure_logger.dart`, `lib/main.dart`, `lib/core/telemetry_service.dart`, `lib/messaging/push_service.dart` |
| **SEC-003** | Hardening `AndroidManifest.xml` (`allowBackup="false"`, `fullBackupContent="false"`, `usesCleartextTraffic="false"`) + XML konfigurasi jaringan & backup | M5 / M8 / M9 | `android/app/src/main/AndroidManifest.xml`, `res/xml/network_security_config.xml`, `res/xml/data_extraction_rules.xml` |
| **SEC-004** | Mendukung `android/key.properties` untuk release signing, mengaktifkan R8 `isMinifyEnabled`/`isShrinkResources`, memperketat `.gitignore`, menambah `.example` | M1 / M7 / M8 | `android/app/build.gradle.kts`, `.gitignore`, `android/key.properties.example`, `.env.example` |
| **SEC-005** | Memisahkan `abstract interface class TokenStore` + `SecureTokenStore`, mengganti `deleteAll()` menjadi selective `delete(key:)` saat logout, menolak token kosong | M9 | `lib/data/token_store.dart`, `lib/providers/auth_provider.dart`, `lib/features/auth/data/repositories/auth_repository_impl.dart` |
| **SEC-006** | Pemisahan `API_BASE_URL` via `--dart-define` dengan validasi wajib HTTPS & larangan kredensial di URL; menambahkan helper certificate pinning siap-pakai | M5 / M8 | `lib/core/app_config.dart`, `lib/data/api_client.dart`, `lib/data/pinned_http.dart` |
| **SEC-007** | Menghapus tombol salin token ke clipboard sistem pada UI | M6 | `lib/pages/widgets/token_display_tile.dart` |

---

## 4. Hasil Verifikasi Lokal Nyata

Seluruh perintah berikut dieksekusi langsung di direktori `15-week-15-secure-mobile-development/campus_notify/`:

| Pemeriksaan | Perintah | Hasil Nyata |
|:---|:---|:---|
| **Formatting** | `dart format --output=none --set-exit-if-changed .` | `Formatted 59 files (0 changed) in 0.98 seconds.` (Exit 0) |
| **Static Analysis** | `flutter analyze --fatal-infos` | `No issues found! (ran in 18.6s)` (Exit 0) |
| **Unit & Widget Tests** | `flutter test` | `00:45 +79: All tests passed!` (79/79 lulus, termasuk 13 tes keamanan & *negative tests* di `test/security_hardening_test.dart`, Exit 0) |
| **Dependency Audit** | `flutter pub outdated --no-dev-dependencies` | Teridentifikasi 24 dependensi *upgradable* di `pubspec.lock` dan 17 dependensi *major-constrained* (mis. `firebase_core 4.15.2 -> 5.2.0`, `firebase_messaging 16.7.0 -> 17.1.0`, `go_router 18.0.1 -> 18.1.5`) untuk dijadwalkan pada pembaruan rutin |
| **Static Secret & Anti-Pattern Scan** | `Select-String` atas `AIza\|http://\|deleteAll(\|developer.log(\|Clipboard.setData\|BEGIN PRIVATE KEY` di `lib/` | 0 secret hardcoded, 0 `http://`, 0 `deleteAll()`, 0 `Clipboard.setData`, dan `developer.log()` hanya berada di dalam `SecureLogger.debug()` yang dijaga `kDebugMode` |
| **Release Build (Obfuscated + R8)** | `flutter build apk --release --obfuscate --split-debug-info=build/symbols` | `Built build\app\outputs\flutter-apk\app-release.apk (48.9MB)` (`509.8s`, Exit 0) + 3 berkas simbol debug (`app.android-arm.symbols`, `app.android-arm64.symbols`, `app.android-x64.symbols`) di `build/symbols/` (ter-ignore di `.gitignore`) |

---

## 5. Jawaban Pertanyaan Refleksi (4 Pertanyaan)

### 1. Mana dua ancaman paling relevan pada aplikasi Anda, dan kontrol apa yang sudah dan belum diterapkan?
1. **Kebocoran Kredensial & Token Sesi (`AST-01` & `AST-02`, OWASP M1/M6/M9):**
   - *Sudah diterapkan:* penyimpanan token di `flutter_secure_storage`, pemindahan Gemini API key ke header `x-goog-api-key` (`SEC-001`), redaksi log + guard `kDebugMode` (`SEC-002`), penonaktifan `allowBackup` + `data_extraction_rules.xml` (`SEC-003`), selective `delete()` saat logout (`SEC-005`), dan penghapusan clipboard token (`SEC-007`).
   - *Belum diterapkan:* pemindahan panggilan Gemini API dari klien BYOK ke backend proxy (`RISK-02`) dan pembatasan API key Firebase + App Check di Firebase Console (`RISK-05`).
2. **Penyadapan Lalu Lintas & Misconfiguration Jaringan (`AST-03`, OWASP M5/M8):**
   - *Sudah diterapkan:* `usesCleartextTraffic="false"`, `network_security_config.xml` (menolak CA buatan pengguna pada build release), validasi wajib HTTPS pada `AppConfig.validateBaseUrl()`, dan penyediaan helper `buildPinnedDio()`.
   - *Belum diterapkan:* pengaktifan certificate pinning ke domain backend kampus produksi lengkap dengan *backup pin* dan rencana rotasi (`RISK-03`), karena endpoint backend saat ini masih placeholder.

### 2. Mengapa pemeriksaan keamanan tidak cukup hanya di klien Flutter? Beri satu contoh alur pada aplikasi Anda.
Karena biner aplikasi Flutter berada sepenuhnya di perangkat milik pengguna (*untrusted client environment*). Penyerang dapat membongkar APK, memodifikasi memori saat runtime, atau langsung mengirim permintaan HTTP ke endpoint server menggunakan `curl`/proxy tanpa melalui UI aplikasi.
- **Contoh alur pada `campus_notify`:** Pada alur login & pengambilan pengumuman (`AuthRepository` + `api_client.dart`), walaupun klien Flutter memvalidasi format email di `LoginPage`, menyembunyikan layar `HomePage` lewat guard `go_router`, dan mengirim header `Authorization: Bearer`, **semua itu dapat dilewati** jika server tidak memverifikasi tanda tangan/masa berlaku JWT serta hak akses (*object-level authorization*) pada setiap permintaan `GET /announcements` atau `POST /tasks`. Oleh karena itu, klien hanya membantu UX dan perlindungan data lokal, sedangkan keputusan otorisasi dan integritas data wajib ditegakkan di server.

### 3. Temuan keamanan apa yang sempat terlewat sebelum review, dan perubahan kode/konfigurasi apa yang paling berdampak?
- **Temuan yang sempat terlewat:**
  1. `AiService` sebelumnya menaruh `apiKey` langsung pada query string `?key=$apiKey` (`SEC-001`).
  2. Pemindaian statis lanjutan menemukan bahwa `lib/messaging/push_service.dart` masih memanggil `developer.log()` secara langsung di 13 titik tanpa guard `kDebugMode` (terlewat pada pemeriksaan manual awal yang hanya fokus pada `main.dart` dan `telemetry_service.dart`).
  3. `TokenStore.clear()` memakai `deleteAll()` sehingga logout diam-diam menghapus `ai_api_key` milik pengguna (`SEC-005`).
- **Perubahan paling berdampak:** Kombinasi **SEC-001** (memindahkan API key ke header `x-goog-api-key`), **SEC-003** (hardening `AndroidManifest.xml` dengan `allowBackup="false"`, `usesCleartextTraffic="false"`, dan `network_security_config.xml`), serta **SEC-002** (`SecureLogger` dengan guard `kDebugMode` + redaksi otomatis) karena secara langsung menutup celah kebocoran kredensial pada layer jaringan, sistem berkas/backup Android, dan log runtime.

### 4. Risiko sisa apa yang masih ada pada rilis saat ini, dan syarat apa yang harus dipenuhi sebelum rilis publik?
Risiko sisa tercatat lengkap di [docs/risk-register.md](docs/risk-register.md), dengan 4 syarat wajib sebelum rilis publik:
1. **Backend autentikasi & otorisasi nyata (`RISK-01`):** Mengganti mock `AuthRepository` dengan verifikasi JWT & kontrol akses di server sebelum menampung data akademik mahasiswa asli.
2. **Backend proxy untuk layanan AI (`RISK-02`):** Memindahkan panggilan Gemini API ke server agar tidak ada API key yang melintas dari perangkat klien.
3. **Upload keystore resmi di CI Secrets (`RISK-04`):** Menyuntikkan `key.properties` dan keystore resmi lewat GitHub Actions Secrets serta menghapus ketergantungan pada fallback debug key.
4. **Pembatasan Firebase & Certificate Pinning backend produksi (`RISK-03`, `RISK-05`):** Mengaktifkan pembatasan package/SHA-1 + Firebase App Check di console, serta mengaktifkan `buildPinnedDio` saat domain backend kampus produksi dan jadwal rotasi sertifikat sudah siap.

---

## 6. Bukti Tangkapan Layar Verifikasi Nyata

Detail lengkap tersedia di [screenshots/README.md](screenshots/README.md). Seluruh tangkapan layar terminal di bawah ini diambil dari hasil eksekusi nyata di mesin lokal (tanpa token/kredensial/PII):

1. **Verifikasi Statis & 79 Unit/Widget Tests** — [screenshots/01_static_checks_and_tests.png](screenshots/01_static_checks_and_tests.png)
2. **Audit Dependensi (`flutter pub outdated`) & Static Secret Scan** — [screenshots/02_pub_outdated_and_secret_scan.png](screenshots/02_pub_outdated_and_secret_scan.png)
3. **Release APK Ter-obfuscate + R8 Minify & Split Debug Info** — [screenshots/03_obfuscated_release_build.png](screenshots/03_obfuscated_release_build.png)

> **Catatan Keterbatasan Lingkungan:** Uji dinamis berbasis perangkat/emulator (`adb shell run-as` dan tangkapan layar UI runtime) belum dijalankan pada mesin ini karena tidak ada perangkat/emulator Android yang terhubung; keterbatasan ini dicatat secara transparan sesuai pedoman modul.
