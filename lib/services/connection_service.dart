import '../models/app_error.dart';
import '../models/device_status.dart';
import 'esp32_api_service.dart';

/// Overall connection state between the mobile app and ESP32.
enum Esp32ConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

/// Handles ESP32 reachability checks (`GET /api/status`), restart detection,
/// and sensor health checks.
class ConnectionService {
  ConnectionService({required this._apiService});

  Esp32ApiService _apiService;
  int? _lastKnownUptime;

  void updateApiService(Esp32ApiService apiService) {
    _apiService = apiService;
    _lastKnownUptime = null;
  }

  /// Checks `/api/status` and returns the parsed [DeviceStatus] alongside
  /// whether an ESP32 restart was detected (uptime decreased).
  Future<({DeviceStatus status, bool restarted})> checkDeviceStatus() async {
    final status = await _apiService.fetchDeviceStatus();
    if (!status.online) {
      throw const Esp32Exception(
        type: Esp32ErrorType.deviceNotFound,
        message: 'Perangkat ESP32 merespons namun berstatus offline.',
      );
    }

    final restarted =
        _lastKnownUptime != null && status.uptime < _lastKnownUptime!;
    _lastKnownUptime = status.uptime;

    return (status: status, restarted: restarted);
  }

  void resetUptimeTracking() {
    _lastKnownUptime = null;
  }
}
