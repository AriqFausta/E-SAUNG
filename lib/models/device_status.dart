/// Represents the status of the ESP32 device returned by `GET /api/status`.
class DeviceStatus {
  const DeviceStatus({
    required this.deviceId,
    required this.deviceName,
    required this.online,
    required this.wifiSsid,
    required this.uptime,
    required this.sensorStatus,
    required this.firmwareVersion,
  });

  final String deviceId;
  final String deviceName;
  final bool online;
  final String wifiSsid;
  final int uptime;
  final String sensorStatus;
  final String firmwareVersion;

  bool get isSensorConnected =>
      sensorStatus.toLowerCase().trim() == 'connected';

  /// Formats [uptime] in seconds into a readable `Xj Ym Zd` string.
  String get formattedUptime {
    if (uptime < 0) return '0d';
    final hours = uptime ~/ 3600;
    final minutes = (uptime % 3600) ~/ 60;
    final seconds = uptime % 60;
    if (hours > 0) {
      return '${hours}j ${minutes}m ${seconds}d';
    }
    if (minutes > 0) {
      return '${minutes}m ${seconds}d';
    }
    return '${seconds}d';
  }

  factory DeviceStatus.fromJson(Map<String, dynamic> json) {
    final deviceId = _parseString(json['device_id']);
    final deviceName = _parseString(json['device_name']);
    final online = json['online'];
    if (deviceId == null || deviceName == null || online is! bool) {
      throw const FormatException(
        'Data status perangkat ESP32 tidak valid atau tidak lengkap.',
      );
    }

    return DeviceStatus(
      deviceId: deviceId,
      deviceName: deviceName,
      online: online,
      wifiSsid: _parseString(json['wifi_ssid']) ?? 'SAUNG-IOT',
      uptime: _parseInt(json['uptime']) ?? 0,
      sensorStatus: _parseString(json['sensor_status']) ?? 'disconnected',
      firmwareVersion: _parseString(json['firmware_version']) ?? '-',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'device_id': deviceId,
      'device_name': deviceName,
      'online': online,
      'wifi_ssid': wifiSsid,
      'uptime': uptime,
      'sensor_status': sensorStatus,
      'firmware_version': firmwareVersion,
    };
  }

  static String? _parseString(dynamic value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
