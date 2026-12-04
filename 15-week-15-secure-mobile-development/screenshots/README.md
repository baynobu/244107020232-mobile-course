# Bukti Tangkapan Layar Pengujian — Minggu 15

> **Aturan Integritas Modul 15:** *"Jangan menyertakan token, kredensial, atau data pribadi pada dokumen dan tangkapan layar. Jangan membuat bukti pengujian yang tidak benar-benar dilakukan."*

Seluruh tangkapan layar di bawah ini merupakan hasil **eksekusi nyata** pada proyek `15-week-15-secure-mobile-development/campus_notify/`:

## 1. Verifikasi Statis (`dart format`, `flutter analyze --fatal-infos`) & 79 Unit/Widget Tests
![Static checks and 79 unit/widget tests](01_static_checks_and_tests.png)

## 2. Audit Dependensi (`flutter pub outdated`) & Static Secret Scan
![Dependency audit and static secret scan](02_pub_outdated_and_secret_scan.png)

## 3. Release Build Ter-obfuscate (`--obfuscate --split-debug-info=build/symbols`) + R8 Minify
![Obfuscated release build and split symbols](03_obfuscated_release_build.png)

---

### Catatan Keterbatasan Lingkungan (Uji Dinamis Perangkat)
Uji dinamis pada perangkat/emulator Android (`adb shell run-as com.example.campus_notify ls shared_prefs` dan tangkapan layar UI `TokenDisplayTile`) tidak dilakukan pada sesi ini karena tidak ada perangkat/emulator yang terhubung. Jika Anda menjalankan aplikasi di emulator/perangkat sendiri, Anda dapat menambahkan screenshot opsional `04_adb_run_as_storage_check.png` dan `05_app_ui_no_token_clipboard.png` dengan menyamarkan seluruh data pribadi/token terlebih dahulu.
