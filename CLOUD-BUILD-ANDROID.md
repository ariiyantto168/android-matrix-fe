# Build Android — Frontend Only

Project ini tidak membutuhkan backend atau deployment server. Data OHLC diambil langsung dari endpoint HTTPS Twelve Data oleh aplikasi Flutter; seluruh analisis teknikal dan penyimpanan jurnal berlangsung di perangkat.

## Persiapan
- Flutter stable
- Android SDK
- JDK 17
- API key Twelve Data yang dimasukkan pengguna melalui menu Pengaturan di aplikasi

## Build

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Hasil APK berada di `build/app/outputs/flutter-apk/app-release.apk`.

API key yang dimasukkan ke aplikasi tersimpan lokal di perangkat. Karena aplikasi client tidak dapat menyembunyikan secret secara sempurna, hindari menyebarkan APK yang telah diisi key pribadi. Data Twelve Data bukan feed Stockity/OTC.
