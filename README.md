# Saung Smart Monitoring

Aplikasi mobile Flutter untuk memantau konsumsi listrik dan mengontrol lampu berbasis IoT menggunakan **ESP32** secara langsung melalui jaringan Wi-Fi lokal (tanpa cloud server, Firebase, atau backend eksternal).

## Fitur Utama

1. **Dashboard**:
   - Menampilkan status koneksi ESP32 (`Connected` / `Disconnected` / `Connecting` / `Reconnecting`).
   - Monitoring kartu angka besar untuk **Tegangan (V)**, **Arus (A)**, **Daya Aktif (W)**, dan **Total Energi (kWh)**.
   - Status ringkas **Lampu Utama** dan ringkasan penggunaan listrik (Frekuensi, Power Factor, Status Sensor PZEM, Kondisi Beban).
2. **Electricity Monitoring**:
   - Grafik real-time menggunakan **FL Chart** untuk Tegangan, Arus, Daya, dan Energi (dibatasi maksimal 30 titik data agar ringan).
   - Mendukung **WebSocket** (`ws://192.168.4.1/ws`) dengan fallback otomatis ke **HTTP Polling setiap 2 detik** (`GET /api/monitoring`).
   - Indikator *stale data* apabila pembaruan data terhenti.
3. **Lamp Control**:
   - Kontrol relay **Lampu Utama** (`ON` / `OFF`) via `POST /api/lampu`.
   - Loading indicator saat menunggu konfirmasi ESP32, pencegahan klik ganda saat request berlangsung, serta dialog konfirmasi sebelum mematikan lampu.
4. **Device Settings**:
   - Informasi perangkat ESP32 (`Device ID`, `Device Name`, `Firmware Version`, `Sensor Status`, `Uptime`, `Connection Status`).
   - Pengaturan IP Address & Wi-Fi SSID yang disimpan lokal menggunakan `SharedPreferences`.
   - Tombol **Test Connection**, **Reconnect**, **Save Device Configuration**, serta toggle **Mode Simulasi (Mock Data)** untuk pengujian UI tanpa perangkat keras ESP32.

## Struktur Project

```text
lib/
├── main.dart
├── models/
│   ├── app_error.dart
│   ├── device_status.dart
│   ├── lamp_status.dart
│   └── monitoring_data.dart
├── providers/
│   ├── device_provider.dart
│   ├── lamp_provider.dart
│   └── monitoring_provider.dart
├── screens/
│   ├── dashboard_screen.dart
│   ├── device_settings_screen.dart
│   ├── lamp_control_screen.dart
│   └── monitoring_screen.dart
├── services/
│   ├── connection_service.dart
│   ├── esp32_api_service.dart
│   ├── storage_service.dart
│   └── websocket_service.dart
├── theme/
│   └── app_theme.dart
└── widgets/
    ├── connection_badge.dart
    ├── lamp_switch.dart
    ├── monitoring_card.dart
    ├── monitoring_chart.dart
    └── stale_data_banner.dart
```

## Konfigurasi Default ESP32

- **Wi-Fi SSID**: `SAUNG-IOT`
- **IP Address Default**: `192.168.4.1`
- **Base URL**: `http://192.168.4.1`
- **WebSocket URL**: `ws://192.168.4.1/ws`

Endpoint yang digunakan:
- `GET /api/status`
- `GET /api/monitoring`
- `GET /api/lampu`
- `POST /api/lampu` (`{"state": "ON"}` / `{"state": "OFF"}`)

## Instalasi & Menjalankan Aplikasi

1. Pastikan Flutter SDK (`>= 3.x`) telah terpasang.
2. Instal dependensi:
   ```bash
   flutter pub get
   ```
3. Jalankan analisis & pengujian:
   ```bash
   flutter analyze
   flutter test
   ```
4. Jalankan aplikasi di perangkat atau emulator:
   ```bash
   flutter run
   ```

> **Tips Pengujian Tanpa Hardware**: Buka tab **Perangkat** → aktifkan **Mode Simulasi (Mock Data)** → tekan **Save Device Configuration**. Anda dapat menonaktifkannya kembali kapan saja untuk terhubung ke ESP32 asli.

## Konfigurasi & Build Android APK

Konfigurasi jaringan lokal sudah diterapkan pada:
- `android/app/src/main/AndroidManifest.xml` (`INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, `android:usesCleartextTraffic="true"`).
- `android/app/src/main/res/xml/network_security_config.xml` (mengizinkan HTTP & WebSocket cleartext lokal ke `192.168.4.1` dan LAN).

Untuk membangun APK release/debug:
```bash
flutter build apk --release
```
Hasil APK berada di `build/app/outputs/flutter-apk/app-release.apk`.

## Petunjuk Konfigurasi & Build iOS

Konfigurasi jaringan lokal sudah diterapkan pada `ios/Runner/Info.plist`:
- `NSLocalNetworkUsageDescription`: izin akses jaringan lokal iOS 14+.
- `NSAppTransportSecurity` dengan `NSAllowsLocalNetworking = true` agar komunikasi HTTP/WS lokal ke `192.168.4.1` diizinkan.

Untuk membangun aplikasi iOS (memerlukan macOS + Xcode):
```bash
cd ios
pod install
cd ..
flutter build ios --release
```
Lalu buka `ios/Runner.xcworkspace` di Xcode untuk signing & distribusi ke perangkat iOS.
