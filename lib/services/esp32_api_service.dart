import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/app_error.dart';
import '../models/device_status.dart';
import '../models/lamp_status.dart';
import '../models/monitoring_data.dart';

/// Contract for communicating with the ESP32 local HTTP REST API.
///
/// Both [HttpEsp32ApiService] (real hardware) and [MockEsp32ApiService]
/// (local simulation) implement this interface so they can be swapped cleanly
/// without touching UI or provider logic.
abstract class Esp32ApiService {
  String get ipAddress;
  String get baseUrl;

  void updateHost(String ipAddress);

  Future<DeviceStatus> fetchDeviceStatus();
  Future<MonitoringData> fetchMonitoringData();
  Future<LampStatus> fetchLampStatus();
  Future<SmartSaungLampsSnapshot> fetchLampsSnapshot();
  Future<LampControlResponse> setLampState(
    String state, {
    String lampKey = 'saung',
  });
  Future<LampControlResponse> setLampMode(
    String mode, {
    required String lampKey,
  });
  Future<LampControlResponse> setLampSchedule({
    required String lampKey,
    required String scheduleOn,
    required String scheduleOff,
  });
  Future<LampControlResponse> syncRtcTime(DateTime dateTime);

  void dispose();
}

/// Real HTTP implementation talking directly to ESP32 over local Wi-Fi.
class HttpEsp32ApiService implements Esp32ApiService {
  HttpEsp32ApiService({
    this._ipAddress = '192.168.4.1',
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 4),
  }) : _client = client ?? http.Client();

  String _ipAddress;
  final http.Client _client;
  final Duration requestTimeout;

  @override
  String get ipAddress => _ipAddress;

  @override
  String get baseUrl => 'http://$_ipAddress';

  @override
  void updateHost(String ipAddress) {
    _ipAddress = ipAddress.trim();
  }

  @override
  Future<DeviceStatus> fetchDeviceStatus() async {
    final json = await _getJson('/api/status');
    try {
      return DeviceStatus.fromJson(json);
    } on FormatException catch (e) {
      throw Esp32Exception(
        type: Esp32ErrorType.invalidSensorData,
        message: e.message,
      );
    }
  }

  @override
  Future<MonitoringData> fetchMonitoringData() async {
    final json = await _getJson('/api/monitoring');
    try {
      return MonitoringData.fromJson(json);
    } on FormatException catch (e) {
      throw Esp32Exception(
        type: Esp32ErrorType.invalidSensorData,
        message: e.message,
      );
    }
  }

  @override
  Future<LampStatus> fetchLampStatus() async {
    final json = await _getJson('/api/lampu');
    try {
      return LampStatus.fromJson(json);
    } on FormatException catch (e) {
      throw Esp32Exception(
        type: Esp32ErrorType.invalidSensorData,
        message: e.message,
      );
    }
  }

  @override
  Future<SmartSaungLampsSnapshot> fetchLampsSnapshot() async {
    final json = await _getJson('/api/lampu');
    try {
      return SmartSaungLampsSnapshot.fromJson(json);
    } on FormatException catch (e) {
      throw Esp32Exception(
        type: Esp32ErrorType.invalidSensorData,
        message: e.message,
      );
    }
  }

  @override
  Future<LampControlResponse> setLampState(
    String state, {
    String lampKey = 'saung',
  }) async {
    final normalized = state.toUpperCase().trim();
    if (normalized != 'ON' && normalized != 'OFF') {
      throw const Esp32Exception(
        type: Esp32ErrorType.lampControlFailed,
        message: 'Perintah lampu harus bernilai ON atau OFF.',
      );
    }
    return _postLampPayload({'lamp': lampKey, 'state': normalized});
  }

  @override
  Future<LampControlResponse> setLampMode(
    String mode, {
    required String lampKey,
  }) async {
    final normalized = mode.toUpperCase().trim();
    if (normalized != 'AUTO' && normalized != 'MANUAL') {
      throw const Esp32Exception(
        type: Esp32ErrorType.lampControlFailed,
        message: 'Mode kontrol harus bernilai AUTO atau MANUAL.',
      );
    }
    return _postLampPayload({'lamp': lampKey, 'mode': normalized});
  }

  @override
  Future<LampControlResponse> setLampSchedule({
    required String lampKey,
    required String scheduleOn,
    required String scheduleOff,
  }) async {
    return _postLampPayload({
      'lamp': lampKey,
      'schedule_on': scheduleOn,
      'schedule_off': scheduleOff,
    });
  }

  @override
  Future<LampControlResponse> syncRtcTime(DateTime dateTime) async {
    String two(int n) => n.toString().padLeft(2, '0');
    final formatted =
        '${dateTime.year}-${two(dateTime.month)}-${two(dateTime.day)},'
        '${two(dateTime.hour)}:${two(dateTime.minute)}:${two(dateTime.second)}';
    return _postLampPayload({'rtc_time': formatted});
  }

  Future<LampControlResponse> _postLampPayload(
    Map<String, dynamic> payload,
  ) async {
    final uri = Uri.parse('$baseUrl/api/lampu');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(requestTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Esp32Exception(
          type: Esp32ErrorType.lampControlFailed,
          message:
              'ESP32 menolak perintah kontrol lampu (HTTP ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const Esp32Exception(
          type: Esp32ErrorType.lampControlFailed,
          message: 'Respons kontrol lampu dari ESP32 tidak valid.',
        );
      }

      final result = LampControlResponse.fromJson(decoded);
      if (!result.success) {
        throw Esp32Exception(
          type: Esp32ErrorType.lampControlFailed,
          message: result.message,
        );
      }
      return result;
    } on TimeoutException {
      throw const Esp32Exception(
        type: Esp32ErrorType.timeout,
        message: 'Waktu tunggu habis saat mengirim perintah ke ESP32.',
      );
    } on SocketException catch (e) {
      throw _mapSocketException(e);
    } on http.ClientException catch (e) {
      throw Esp32Exception(
        type: Esp32ErrorType.deviceNotFound,
        message: 'Gagal terhubung ke ESP32 di $_ipAddress.',
        detail: e.message,
      );
    } on FormatException {
      throw const Esp32Exception(
        type: Esp32ErrorType.lampControlFailed,
        message: 'Format respons kontrol lampu dari ESP32 tidak dapat dibaca.',
      );
    }
  }

  Future<Map<String, dynamic>> _getJson(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final response = await _client.get(uri).timeout(requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Esp32Exception(
          type: Esp32ErrorType.deviceNotFound,
          message:
              'ESP32 mengembalikan status HTTP ${response.statusCode} pada $path.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const Esp32Exception(
          type: Esp32ErrorType.invalidSensorData,
          message: 'Format JSON dari ESP32 tidak valid.',
        );
      }
      return decoded;
    } on TimeoutException {
      throw Esp32Exception(
        type: Esp32ErrorType.timeout,
        message:
            'Koneksi ke ESP32 ($_ipAddress) timeout. Pastikan perangkat aktif dan Anda terhubung ke Wi-Fi SAUNG-IOT.',
      );
    } on SocketException catch (e) {
      throw _mapSocketException(e);
    } on http.ClientException catch (e) {
      throw Esp32Exception(
        type: Esp32ErrorType.deviceNotFound,
        message:
            'Perangkat ESP32 tidak ditemukan di $_ipAddress. Pastikan HP terhubung ke Wi-Fi SAUNG-IOT.',
        detail: e.message,
      );
    } on FormatException {
      throw const Esp32Exception(
        type: Esp32ErrorType.invalidSensorData,
        message: 'Data JSON dari ESP32 tidak valid atau rusak.',
      );
    }
  }

  Esp32Exception _mapSocketException(SocketException e) {
    final msg = e.message.toLowerCase();
    if (msg.contains('network is unreachable') ||
        msg.contains('no route to host') ||
        msg.contains('software caused connection abort')) {
      return const Esp32Exception(
        type: Esp32ErrorType.notConnectedToEspWifi,
        message:
            'HP belum terhubung ke jaringan Wi-Fi ESP32 (SAUNG-IOT). Silakan sambungkan Wi-Fi terlebih dahulu.',
      );
    }
    return Esp32Exception(
      type: Esp32ErrorType.deviceNotFound,
      message:
          'ESP32 tidak dapat dijangkau di $_ipAddress. Periksa IP Address atau daya perangkat.',
      detail: e.message,
    );
  }

  @override
  void dispose() {
    _client.close();
  }
}

/// Shared mock state matching Smart Saung ESP32 (Saung + Pendopo + Schedule + RTC).
class MockEsp32State {
  bool saungOn = true;
  bool pendopoOn = false;
  bool saungAuto = true;
  bool pendopoAuto = true;
  String saungScheduleOn = '17:50';
  String saungScheduleOff = '06:00';
  String pendopoScheduleOn = '18:00';
  String pendopoScheduleOff = '05:30';
  Duration rtcOffset = Duration.zero;

  double energyKwh = 8.42;
  int uptimeSeconds = 3600;
  final Random _random = Random();

  String get formattedRtcTime {
    final now = DateTime.now().add(rtcOffset);
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Evaluates AUTO schedules against the simulated RTC time, matching ESP32 logic.
  void evaluateAutoSchedules() {
    final now = DateTime.now().add(rtcOffset);
    final nowMinutes = now.hour * 60 + now.minute;

    if (saungAuto) {
      saungOn = _isScheduleActive(nowMinutes, saungScheduleOn, saungScheduleOff);
    }
    if (pendopoAuto) {
      pendopoOn =
          _isScheduleActive(nowMinutes, pendopoScheduleOn, pendopoScheduleOff);
    }
  }

  static bool _isScheduleActive(int nowMinutes, String onStr, String offStr) {
    final on = _parseMinutes(onStr);
    final off = _parseMinutes(offStr);
    if (on == null || off == null || on == off) return false;
    if (on < off) {
      return nowMinutes >= on && nowMinutes < off;
    }
    // Crosses midnight (e.g. 17:50 - 06:00)
    return nowMinutes >= on || nowMinutes < off;
  }

  static int? _parseMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  MonitoringData nextReading() {
    uptimeSeconds += 2;
    evaluateAutoSchedules();
    final voltage = 219.0 + _random.nextDouble() * 3.5;
    final baseCurrent =
        0.15 + (saungOn ? 0.95 : 0.0) + (pendopoOn ? 0.85 : 0.0);
    final current = baseCurrent + _random.nextDouble() * 0.25;
    final powerFactor = 0.93 + _random.nextDouble() * 0.05;
    final power = voltage * current * powerFactor;
    energyKwh += (power / 1000.0) * (2.0 / 3600.0);

    return MonitoringData(
      voltage: double.parse(voltage.toStringAsFixed(1)),
      current: double.parse(current.toStringAsFixed(2)),
      power: double.parse(power.toStringAsFixed(1)),
      energy: double.parse(energyKwh.toStringAsFixed(3)),
      frequency:
          double.parse((49.9 + _random.nextDouble() * 0.2).toStringAsFixed(1)),
      powerFactor: double.parse(powerFactor.toStringAsFixed(2)),
      timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      receivedAt: DateTime.now(),
    );
  }
}

/// Mock implementation of [Esp32ApiService] for UI development and testing
/// without physical ESP32 hardware.
class MockEsp32ApiService implements Esp32ApiService {
  MockEsp32ApiService({
    this._ipAddress = '192.168.4.1',
    MockEsp32State? sharedState,
  }) : _state = sharedState ?? MockEsp32State();

  String _ipAddress;
  final MockEsp32State _state;

  @override
  String get ipAddress => _ipAddress;

  @override
  String get baseUrl => 'http://$_ipAddress';

  @override
  void updateHost(String ipAddress) {
    _ipAddress = ipAddress.trim();
  }

  @override
  Future<DeviceStatus> fetchDeviceStatus() async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return DeviceStatus(
      deviceId: 'SAUNG_ESP32_001',
      deviceName: 'Saung Monitor (Simulasi)',
      online: true,
      wifiSsid: 'SAUNG-IOT',
      uptime: _state.uptimeSeconds,
      sensorStatus: 'connected',
      firmwareVersion: '1.0.0',
    );
  }

  @override
  Future<MonitoringData> fetchMonitoringData() async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return _state.nextReading();
  }

  @override
  Future<LampStatus> fetchLampStatus() async {
    final snapshot = await fetchLampsSnapshot();
    return snapshot.lamps.first;
  }

  @override
  Future<SmartSaungLampsSnapshot> fetchLampsSnapshot() async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    _state.evaluateAutoSchedules();
    return SmartSaungLampsSnapshot(
      rtcTime: _state.formattedRtcTime,
      lamps: [
        LampStatus(
          lampId: 1,
          key: 'saung',
          lampName: 'Lampu Saung',
          state: _state.saungOn ? 'ON' : 'OFF',
          relayStatus: _state.saungOn,
          controlMode: _state.saungAuto ? 'auto' : 'manual',
          scheduleOn: _state.saungScheduleOn,
          scheduleOff: _state.saungScheduleOff,
        ),
        LampStatus(
          lampId: 2,
          key: 'pendopo',
          lampName: 'Lampu Pendopo',
          state: _state.pendopoOn ? 'ON' : 'OFF',
          relayStatus: _state.pendopoOn,
          controlMode: _state.pendopoAuto ? 'auto' : 'manual',
          scheduleOn: _state.pendopoScheduleOn,
          scheduleOff: _state.pendopoScheduleOff,
        ),
      ],
    );
  }

  @override
  Future<LampControlResponse> setLampState(
    String state, {
    String lampKey = 'saung',
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final normalized = state.toUpperCase().trim();
    if (normalized != 'ON' && normalized != 'OFF') {
      throw const Esp32Exception(
        type: Esp32ErrorType.lampControlFailed,
        message: 'Perintah lampu tidak valid.',
      );
    }
    final turnOn = normalized == 'ON';
    if (lampKey == 'pendopo') {
      _state.pendopoAuto = false;
      _state.pendopoOn = turnOn;
    } else {
      _state.saungAuto = false;
      _state.saungOn = turnOn;
    }
    final label = lampKey == 'pendopo' ? 'Lampu Pendopo' : 'Lampu Saung';
    return LampControlResponse(
      success: true,
      state: normalized,
      message: '$label berhasil ${turnOn ? 'dinyalakan' : 'dimatikan'}',
    );
  }

  @override
  Future<LampControlResponse> setLampMode(
    String mode, {
    required String lampKey,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final isAuto = mode.toUpperCase().trim() == 'AUTO';
    if (lampKey == 'pendopo') {
      _state.pendopoAuto = isAuto;
    } else {
      _state.saungAuto = isAuto;
    }
    _state.evaluateAutoSchedules();
    final updatedOn = lampKey == 'pendopo' ? _state.pendopoOn : _state.saungOn;
    final label = lampKey == 'pendopo' ? 'Lampu Pendopo' : 'Lampu Saung';
    return LampControlResponse(
      success: true,
      state: updatedOn ? 'ON' : 'OFF',
      message: '$label diatur ke mode ${isAuto ? 'AUTO' : 'MANUAL'}',
    );
  }

  @override
  Future<LampControlResponse> setLampSchedule({
    required String lampKey,
    required String scheduleOn,
    required String scheduleOff,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (lampKey == 'pendopo') {
      _state.pendopoScheduleOn = scheduleOn;
      _state.pendopoScheduleOff = scheduleOff;
    } else {
      _state.saungScheduleOn = scheduleOn;
      _state.saungScheduleOff = scheduleOff;
    }
    _state.evaluateAutoSchedules();
    final updatedOn = lampKey == 'pendopo' ? _state.pendopoOn : _state.saungOn;
    final label = lampKey == 'pendopo' ? 'Lampu Pendopo' : 'Lampu Saung';
    return LampControlResponse(
      success: true,
      state: updatedOn ? 'ON' : 'OFF',
      message: 'Jadwal $label disimpan ($scheduleOn - $scheduleOff)',
    );
  }

  @override
  Future<LampControlResponse> syncRtcTime(DateTime dateTime) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _state.rtcOffset = dateTime.difference(DateTime.now());
    _state.evaluateAutoSchedules();
    return LampControlResponse(
      success: true,
      state: _state.saungOn ? 'ON' : 'OFF',
      message: 'Waktu RTC berhasil disinkronkan (${_state.formattedRtcTime})',
    );
  }

  @override
  void dispose() {}
}
