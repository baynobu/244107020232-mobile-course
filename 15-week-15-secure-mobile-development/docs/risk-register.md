# Risk Register — Campus Notify (Minggu 15)

Dokumen ini mencatat **risiko sisa (*residual risks*)** setelah seluruh perbaikan hardening Minggu 15 diterapkan, beserta keputusan pengelolaan risiko (terima / mitigasi terjadwal) dan justifikasi teknisnya.

---

## 1. Daftar Risiko Sisa (*Residual Risk Register*)

| ID | Risiko Sisa | Kategori OWASP | Tingkat Risiko Sisa | Keputusan | Pemilik & Batas Waktu | Justifikasi & Rencana Mitigasi Lanjutan |
|:---|:---|:---:|:---:|:---|:---|:---|
| **RISK-01** | **Autentikasi masih menggunakan mock client-side (`AuthRepository`)** tanpa verifikasi JWT dan otorisasi server nyata (IDOR / bypass klien tetap mungkin jika dianggap produksi). | **M3** | **Tinggi** *(di produksi)* / **Rendah** *(lingkup praktikum)* | **Diterima sementara** *(khusus lingkup prototipe akademik)* | Pengembang aplikasi / sebelum rilis produksi | Modul 1–15 belum menyediakan backend server kampus produksi. Klien sudah dipisahkan melalui abstraksi `AuthRepository` dan `TokenStore` sehingga dapat langsung disambungkan ke backend OAuth2/Firebase Auth saat tersedia. Tidak boleh dipublikasikan dengan data mahasiswa asli sebelum otorisasi server aktif. |
| **RISK-02** | **Kunci API Gemini masih dipanggil langsung dari perangkat klien** (dimasukkan pengguna dan disimpan di `flutter_secure_storage`). Pengguna dengan perangkat di-root atau proxy debug tetap dapat membaca key miliknya sendiri saat transit. | **M1** | **Sedang** | **Diterima sementara** *(dengan kontrol BYOK)* | Pengembang aplikasi / fase integrasi backend | Aplikasi tidak menanamkan API key milik pengembang di kode/binary; fitur ini memakai model *Bring Your Own Key* (BYOK) milik penguji sendiri dan sudah dipindah ke header `x-goog-api-key` (SEC-001). Untuk produksi nyata, panggilan Gemini wajib dipindahkan ke backend proxy dengan kuota per pengguna. |
| **RISK-03** | **Certificate pinning (`buildPinnedDio`) belum diaktifkan ke endpoint produksi** karena domain backend masih placeholder (`https://example-campus-api.test`) dan tidak disarankan mem-pin domain pihak ketiga (`googleapis.com`) yang rotasi sertifikatnya di luar kendali kita. | **M5** | **Sedang** | **Diterima sementara** | Pengembang aplikasi / saat domain backend produksi tersedia | Mem-pin sertifikat domain pihak ketiga berisiko memutus akses seluruh pengguna saat CA dirotasi (risiko operasional). Saat ini komunikasi dilindungi oleh TLS standar + `network_security_config.xml` (menolak cleartext & user CA pada release). Helper `buildPinnedDio` sudah siap dan teruji untuk diaktifkan begitu backend kampus + rencana rotasi + backup pin tersedia. |
| **RISK-04** | **Fallback ke debug signing key di `build.gradle.kts`** apabila `android/key.properties` tidak ditemukan pada mesin lokal/CI. | **M7 / M8** | **Sedang** | **Diterima dengan syarat** | Pengembang / CI maintainer | Fallback dipertahankan semata agar pipeline kompilasi praktikum dapat berjalan tanpa menyimpan keystore di repositori publik. **Syarat keras:** APK/AAB yang dibangun tanpa `key.properties` dilarang didistribusikan ke pengguna akhir; rilis resmi wajib menyuntikkan keystore melalui GitHub Actions Secrets. |
| **RISK-05** | **`android/app/google-services.json` tercatat dalam riwayat Git** dari minggu praktikum sebelumnya (Minggu 6–14). | **M1 / M8** | **Rendah–Sedang** | **Dimonitor & dibatasi di Firebase Console** | Pemilik proyek Firebase | File `google-services.json` memuat `api_key` klien Firebase yang secara desain memang ikut terkompilasi ke APK Android (bukan private secret), namun tetap berisiko penyalahgunaan kuota jika tidak dibatasi. Mitigasi wajib di sisi Firebase Console: terapkan **API Key Application Restrictions** (Android package name + SHA-1) dan **Firebase App Check**. |
| **RISK-06** | **Tidak menerapkan deteksi root/jailbreak dan `FLAG_SECURE` global** pada seluruh layar aplikasi. | **M7 / M6** | **Rendah** | **Diterima** | Pengembang aplikasi | Deteksi root di klien mudah di-bypass dan sering memicu *false positive* pada ROM khusus, sedangkan `FLAG_SECURE` pada halaman pengumuman publik mengganggu kegunaan mahasiswa (tidak bisa menyimpan tangkapan layar jadwal). Kontrol diprioritaskan pada penyimpanan aman (`flutter_secure_storage`) dan menyembunyikan token penuh di UI. |

---

## 2. Kriteria Eskalasi (Kapan Risiko Tidak Lagi Boleh Diterima)

Keputusan penerimaan risiko di atas **otomatis batal** dan wajib diperbaiki sebelum rilis apabila salah satu kondisi berikut terpenuhi:
1. Aplikasi dihubungkan ke data akademik asli mahasiswa (NIM, nilai, transkrip, KRS) $\rightarrow$ **RISK-01** dan **RISK-02** menjadi *blocker*.
2. Aplikasi didistribusikan ke Google Play Store (Closed/Open/Production) $\rightarrow$ **RISK-04** wajib diganti dengan upload keystore resmi di CI Secrets + Play App Signing.
3. Backend kampus produksi sudah aktif dengan domain milik institusi $\rightarrow$ **RISK-03** wajib mengaktifkan `buildPinnedDio` lengkap dengan *backup pin* dan jadwal rotasi sertifikat.
