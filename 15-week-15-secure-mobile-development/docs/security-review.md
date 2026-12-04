# Security Review — Campus Notify (Minggu 15)

| Atribut | Informasi |
|:---|:---|
| **Aplikasi** | `campus_notify` (v1.4.0+14 $\rightarrow$ v1.5.0+15) |
| **Reviewer** | ABDUL RAHMAN HANIF DARMAWAN (244107020232 / TI-3G) |
| **Metode** | Review statis kode & manifest, grep indikator sensitif, audit dependensi (`flutter pub outdated`), pengujian unit/widget negatif, serta review berbantuan AI dengan verifikasi manual |

---

## 1. Ringkasan Temuan & Status Hardening

| ID | Temuan | OWASP 2024 | Kemungkinan | Severity | Status |
|:---|:---|:---:|:---:|:---:|:---:|
| **SEC-001** | API Key Google Gemini dikirim melalui URL query string (`?key=...`) | **M1 / M5** | Tinggi | **Tinggi** | **Diperbaiki** |
| **SEC-002** | `developer.log()` tidak dibatasi `kDebugMode` dan tanpa redaksi otomatis | **M6 / M8** | Sedang | **Sedang** | **Diperbaiki** |
| **SEC-003** | `AndroidManifest.xml` tidak menonaktifkan `allowBackup` / `usesCleartextTraffic` dan belum memiliki `networkSecurityConfig` | **M5 / M8 / M9** | Tinggi | **Tinggi** | **Diperbaiki** |
| **SEC-004** | `android/app/build.gradle.kts` selalu menandatangani build release dengan `debug` key, tanpa R8 minify/shrink, dan `.gitignore` belum menutup `.env` / `key.properties` | **M1 / M7 / M8** | Tinggi | **Tinggi** | **Diperbaiki** *(dengan syarat RISK-04)* |
| **SEC-005** | `TokenStore.clear()` & `AuthRepositoryImpl.clearSession()` memakai `deleteAll()` dan `TokenStore` belum berupa abstraksi yang mudah diuji | **M9** | Sedang | **Sedang** | **Diperbaiki** |
| **SEC-006** | Base URL API di-hardcode di `api_client.dart` tanpa pemisahan environment (`--dart-define`) dan tanpa validasi wajib HTTPS | **M5 / M8** | Sedang | **Sedang** | **Diperbaiki** |
| **SEC-007** | `TokenDisplayTile` menyediakan tombol salin token ke clipboard sistem | **M6** | Rendah | **Rendah** | **Diperbaiki** |

---

## 2. Detail Temuan, Bukti Sebelum/Sesudah, dan Verifikasi

### SEC-001 — API Key Google Gemini ditaruh di URL Query String
- **Bukti (Sebelum):** `lib/ai/ai_service.dart` membangun URL `.../generateContent?key=$apiKey`. Nilai query string berisiko tercatat di log proxy jaringan, riwayat HTTP client, maupun pesan stack trace saat gagal koneksi.
- **Dampak:** Kebocoran kunci API Gemini milik pengguna sehingga dapat disalahgunakan untuk menghabiskan kuota atau memicu tagihan tidak sah.
- **Mitigasi (Sesudah):** Memisahkan `AiService.buildApiUri(targetModel)` (tanpa query string) dan mengirim key melalui HTTP header `x-goog-api-key` via `AiService.buildHeaders(apiKey)`.
- **Cara Verifikasi:** Unit test di `test/security_hardening_test.dart` (`SEC-001`) memverifikasi URL tidak mengandung `key=` dan request aktual mengirim header `x-goog-api-key`.
- **Status:** **Diperbaiki**.

### SEC-002 — Logging Tidak Dibatasi `kDebugMode` dan Tanpa Redaksi
- **Bukti (Sebelum):** `lib/main.dart`, `lib/core/telemetry_service.dart`, dan `lib/messaging/push_service.dart` memanggil `developer.log(...)` secara langsung tanpa memeriksa `kDebugMode`.
- **Dampak:** Pada build release, pesan diagnostik tetap berpotensi keluar ke log perangkat (*logcat*) dan membocorkan metadata operasional atau token jika terjadi kesalahan pemanggilan.
- **Mitigasi (Sesudah):** Membuat `lib/core/secure_logger.dart` (`SecureLogger.debug`) yang langsung berhenti jika `!kDebugMode` dan menerapkan regex `SecureLogger.redact()` untuk menyamarkan Bearer token, JWT, Google API key (`AIza...`), parameter `password`/`secret`/`token`, serta email (termasuk pada parameter `error`). Seluruh pemanggilan `developer.log` di `main.dart`, `telemetry_service.dart`, dan `push_service.dart` diganti ke `SecureLogger.debug`.
- **Cara Verifikasi:** Unit test `SEC-002` di `test/security_hardening_test.dart` menguji `SecureLogger.redact()` pada string campuran JWT, Bearer, API key, password, dan email.
- **Status:** **Diperbaiki**.

### SEC-003 — Misconfiguration Backup & Jaringan pada `AndroidManifest.xml`
- **Bukti (Sebelum):** `android/app/src/main/AndroidManifest.xml` tidak mendefinisikan `android:allowBackup`, `android:fullBackupContent`, `android:dataExtractionRules`, `android:usesCleartextTraffic`, maupun `android:networkSecurityConfig`.
- **Dampak:** Data aplikasi berisiko ikut ter-backup ke cloud/transfer perangkat, dan aplikasi tidak secara eksplisit memblokir lalu lintas HTTP cleartext maupun CA buatan pengguna di build release.
- **Mitigasi (Sesudah):**
  - Menambahkan atribut `android:allowBackup="false"`, `android:fullBackupContent="false"`, `android:dataExtractionRules="@xml/data_extraction_rules"`, `android:usesCleartextTraffic="false"`, dan `android:networkSecurityConfig="@xml/network_security_config"`.
  - Menambahkan `android/app/src/main/res/xml/network_security_config.xml` (`cleartextTrafficPermitted="false"`, hanya trust CA `system` di release, `user` hanya di `debug-overrides`).
  - Menambahkan `android/app/src/main/res/xml/data_extraction_rules.xml` yang mengecualikan seluruh domain dari cloud backup dan device transfer.
- **Cara Verifikasi:** Inspeksi statis manifest & XML serta kompilasi build release Android.
- **Status:** **Diperbaiki**.

### SEC-004 — Konfigurasi Signing Release, Minify/R8, dan Higiene `.gitignore`
- **Bukti (Sebelum):** `android/app/build.gradle.kts` menetapkan `signingConfig = signingConfigs.getByName("debug")` tanpa `isMinifyEnabled` / `isShrinkResources`, dan `.gitignore` di root proyek Flutter belum mengecualikan `key.properties`, `*.jks`, `*.keystore`, `.env`, serta `/build/symbols/`.
- **Dampak:** Build release mudah dibongkar (tanpa R8/obfuscation) dan berisiko ditandatangani dengan kunci debug atau mengalami kebocoran keystore/env ke riwayat Git.
- **Mitigasi (Sesudah):**
  - Memperbarui `build.gradle.kts` agar membaca `android/key.properties` bila tersedia serta mengaktifkan `isMinifyEnabled = true` dan `isShrinkResources = true`.
  - Memperbarui `.gitignore` dan menambahkan berkas template `android/key.properties.example` serta `.env.example` (tanpa nilai rahasia).
- **Cara Verifikasi:** Pemeriksaan file `build.gradle.kts`, `.gitignore`, dan kompilasi release obfuscated (`flutter build apk --release --obfuscate --split-debug-info=build/symbols`).
- **Status:** **Diperbaiki** *(risiko fallback debug key lokal dicatat di `RISK-04`)*.

### SEC-005 — Penghapusan Berlebih (`deleteAll`) & Abstraksi `TokenStore`
- **Bukti (Sebelum):** `lib/data/token_store.dart` dan `lib/features/auth/data/repositories/auth_repository_impl.dart` memanggil `_storage.deleteAll()` saat logout, sehingga ikut menghapus `ai_api_key` milik pengguna. Selain itu `TokenStore` belum berupa `abstract interface class` sehingga sulit diuji dengan fake.
- **Dampak:** Logout menghapus data lain di secure storage secara tidak sengaja; logika sesi sulit diuji secara terisolasi.
- **Mitigasi (Sesudah):** Memisahkan `abstract interface class TokenStore` dan implementasi `SecureTokenStore` yang menghapus hanya `access_token` dan `refresh_token` secara eksplisit serta menolak input token kosong.
- **Cara Verifikasi:** Unit test `SEC-005` (termasuk uji negatif token kosong dan simulasi HTTP 401 + refresh gagal memicu `clear()` & `onForceLogout`).
- **Status:** **Diperbaiki**.

### SEC-006 — Hardcoded Base URL tanpa Validasi HTTPS
- **Bukti (Sebelum):** `lib/data/api_client.dart` menanamkan `baseUrl: 'https://example-campus-api.test'` secara langsung tanpa pemisahan environment maupun validasi skema.
- **Dampak:** Kesalahan konfigurasi environment (misalnya memasukkan `http://...`) dapat menyebabkan header `Authorization: Bearer` terkirim melalui cleartext.
- **Mitigasi (Sesudah):** Membuat `lib/core/app_config.dart` dengan `String.fromEnvironment('API_BASE_URL', ...)` dan `AppConfig.validateBaseUrl()` yang menolak URL non-HTTPS, URL tidak valid, serta URL yang mengandung kredensial `user:pass@`.
- **Cara Verifikasi:** Unit test negatif `SEC-006` di `test/security_hardening_test.dart`.
- **Status:** **Diperbaiki**.

### SEC-007 — Eksposur Clipboard pada `TokenDisplayTile`
- **Bukti (Sebelum):** `lib/pages/widgets/token_display_tile.dart` memiliki `IconButton` yang memanggil `Clipboard.setData(...)` untuk menyalin nilai token ke clipboard sistem.
- **Dampak:** Clipboard Android dapat diakses oleh aplikasi/keyboard lain dan berisiko jika suatu saat widget digunakan ulang dengan data sensitif.
- **Mitigasi (Sesudah):** Menghapus tombol salin dan dependensi `flutter/services.dart` dari `TokenDisplayTile`.
- **Cara Verifikasi:** Widget test `SEC-007` memverifikasi `Icons.copy` tidak lagi dirender.
- **Status:** **Diperbaiki**.

---

## 3. AI Prompt Challenge, AI Verification Checklist & Refactoring Challenge

### A. Prompt yang Dikirim (Konteks Disamarkan)
> **Peran:** reviewer keamanan aplikasi mobile.  
> **Konteks:** aplikasi Flutter, autentikasi JWT, Dio, penyimpanan lokal (`flutter_secure_storage`), dan klien HTTP ke LLM API.  
> **Tugas:** petakan potongan kode `AiService`, `TokenStore`, `api_client.dart`, dan `AndroidManifest.xml` (URL, nama proyek, dan key sudah disamarkan menjadi placeholder) ke OWASP Mobile Top 10 (2024). Untuk setiap temuan, berikan: kategori, alasan, dampak, bukti yang perlu diperiksa, dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.

### B. Ringkasan Temuan AI & Verifikasi Manual (*AI Verification Checklist*)

| No | Temuan / Saran AI | Hasil Verifikasi Manual | Keputusan |
|:---:|:---|:---|:---|
| 1 | `AiService` menaruh API key di query parameter `?key=$apiKey` (M1/M5) | **Valid** — terbukti di `lib/ai/ai_service.dart:29`. Dokumentasi resmi Gemini API mendukung header `x-goog-api-key`. | **Diterima & direfaktor (SEC-001)** |
| 2 | `AndroidManifest.xml` belum menonaktifkan `allowBackup` dan `usesCleartextTraffic` (M8/M9) | **Valid** — terbukti di `android/app/src/main/AndroidManifest.xml`. | **Diterima & diterapkan (SEC-003)** |
| 3 | `flutter_secure_storage` masih menggunakan opsi default Android; sarankan menambahkan `AndroidOptions(encryptedSharedPreferences: true)` | **Ditolak (Usang / Verifikasi Versi Paket)** — Proyek ini memakai `flutter_secure_storage: ^11.2.0` (di mana `EncryptedSharedPreferences` Jetpack Security sudah deprecated/digantikan mekanisme cipher bawaan v10+). Menambahkan flag usang dapat menimbulkan peringatan deprecation atau ketidakkonsistenan migrasi. | **Ditolak setelah cek versi paket** |
| 4 | Sarankan mem-pin sertifikat SSL domain `generativelanguage.googleapis.com` di klien | **Ditolak (Risiko Operasional)** — Domain tersebut milik pihak ketiga (Google) yang rotasi sertifikatnya di luar kendali kita. Mem-pin domain pihak ketiga justru berisiko membuat fitur AI mati total saat sertifikat berganti. | **Ditolak & dicatat di RISK-03** |

### C. Refactoring Challenge (Temuan Prioritas Tinggi: SEC-001)
- **Sebelum:** `https://generativelanguage.googleapis.com/v1beta/models/$targetModel:generateContent?key=$apiKey`
- **Sesudah:** URL bersih tanpa query string + header `'x-goog-api-key': apiKey`.
- **Verifikasi:** Ditambahkan 2 unit test pada `test/security_hardening_test.dart` yang menangkap `http.BaseRequest` aktual dan memastikan key tidak muncul di URL serta terkirim pada header yang benar.

---

## 4. Mini Project / Industry Challenge — Security Review Aplikasi Kampus

### A. Tiga Aset Paling Kritis & Ancamannya
1. **Token Sesi Mahasiswa (`access_token` & `refresh_token`)** — Ancaman: pencurian sesi (*session hijacking*) lewat backup tidak terenkripsi, logcat, atau penyadapan jaringan publik.
2. **Kredensial & API Key Layanan Eksternal (`ai_api_key` / backend secrets)** — Ancaman: ekstraksi dari binary, query string URL, atau riwayat Git untuk penyalahgunaan kuota.
3. **Data Akademik & Privasi Mahasiswa (email, jadwal, riwayat chat AI)** — Ancaman: kebocoran PII ke layanan analitik/crash reporting yang melanggar UU No. 27 Tahun 2022 (UU PDP).

### B. Dua Kontrol Wajib Diterapkan vs Dua Risiko yang Diterima Secara Sadar
- **Kontrol Wajib 1 — Perlindungan Transit & Manifest (`SEC-001`, `SEC-003`, `SEC-006`):** HTTPS-only, `usesCleartextTraffic="false"`, `network_security_config.xml` (tolak CA pengguna di release), `allowBackup="false"`, dan larangan menaruh key/token di URL.
- **Kontrol Wajib 2 — Penyimpanan Aman & Redaksi Log (`SEC-002`, `SEC-005`):** Token disimpan di Keystore/Keychain melalui abstraksi `TokenStore`, pembersihan selektif saat logout, dan redaksi otomatis log/telemetri.
- **Risiko Diterima 1 — Certificate Pinning ditunda sampai backend kampus produksi aktif (`RISK-03`):** Menghindari *self-inflicted outage* akibat mem-pin domain pihak ketiga atau domain placeholder tanpa rencana rotasi.
- **Risiko Diterima 2 — Tanpa deteksi root/jailbreak & tanpa `FLAG_SECURE` global (`RISK-06`):** Menjaga kegunaan mahasiswa (screenshot jadwal) dan menghindari *false positive* perangkat sambil tetap mengandalkan otorisasi server & enkripsi OS.

### C. Rencana Verifikasi dalam 1 Sprint (2 Minggu)
- **Hari 1–3:** Threat modeling, review statis (`flutter analyze --fatal-infos`, grep pola secret, audit `AndroidManifest.xml`), dan audit dependensi (`flutter pub outdated`).
- **Hari 4–7:** Implementasi hardening kode + penambahan unit/widget test negatif (401 refresh gagal, URL HTTP ditolak, redaksi log, selective clear).
- **Hari 8–10:** Uji dinamis pada emulator/perangkat milik sendiri (verifikasi `adb shell run-as` bahwa token tidak muncul di `shared_prefs` plaintext, uji build release `--obfuscate --split-debug-info`, pemindaian opsional APK dengan MobSF).
- **Hari 11–14:** Perbaikan temuan uji dinamis, pembaruan `risk-register.md`, dan *security sign-off* sebelum rilis beta.

### D. Trade-off Keamanan, Kegunaan (*Usability*), dan Jadwal
- **Keamanan vs Kegunaan:** Menonaktifkan clipboard di `TokenDisplayTile` dan mewajibkan HTTPS-only tidak mengganggu pengguna akhir, sedangkan `FLAG_SECURE` global sengaja tidak dipasang agar mahasiswa tetap dapat menangkap layar pengumuman publik.
- **Keamanan vs Jadwal:** Membangun backend proxy untuk Gemini API dan sistem rotasi pin sertifikat membutuhkan usaha lintas tim (backend + DevOps) yang melampaui 1 sprint; oleh karena itu dipilih kontrol klien berdaya ungkit tinggi terlebih dahulu dan risiko sisa dicatat eksplisit dengan syarat eskalasi sebelum rilis produksi.
