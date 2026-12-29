# Matrix Signal V5 — Android Frontend Only

Aplikasi Flutter Android mandiri: seluruh perhitungan indikator, pembentukan sinyal, chart, penyimpanan jurnal, dan ekspor CSV berjalan di perangkat. Tidak ada Node.js, server, endpoint backend, atau database backend.

## Sumber data
Aplikasi mengambil OHLC langsung dari Twelve Data (`https://api.twelvedata.com/time_series`). Masukkan API key Twelve Data melalui ikon Pengaturan di aplikasi. Key disimpan lokal menggunakan SharedPreferences dan tidak ditanam di source code.

**Penting:** API key di aplikasi client dapat diekstrak dari perangkat. Gunakan key khusus dengan batas kuota, jangan bagikan key pribadi, dan rotasi key yang pernah terpapar di arsip/source publik. Data Twelve Data adalah harga referensi, bukan feed Stockity/OTC; hasil dapat berbeda dari platform.

## Logika sinyal
- Hanya candle tertutup yang dipakai; candle terbaru dikeluarkan.
- Minimal 35 candle tertutup.
- EMA 9/21, MACD 12/26/9, RSI Wilder 14, dan konfirmasi candle.
- BUY/SELL hanya jika keempat kondisi searah; selain itu WAIT.
- Persentase di layar adalah konfirmasi teknikal, bukan probabilitas menang atau win rate.

## Fitur
- Aset forex dan logam yang tersedia di aplikasi.
- Timeframe 1, 5, 15, 30 menit dan 1 jam.
- Pembaruan otomatis setiap 60 detik.
- Grafik candlestick native.
- Jurnal WIN/LOSS lokal dan ekspor CSV.

## Build APK
Dengan Flutter stable, Android SDK, dan JDK 17:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

APK: `build/app/outputs/flutter-apk/app-release.apk`

Belum ada klaim APK sudah berhasil dibuild atau diuji pada perangkat. Uji dulu di akun demo. Tidak ada win rate yang dijamin.
