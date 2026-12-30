/// Categorized error types for ESP32 IoT communication and sensor handling.
enum Esp32ErrorType {
  deviceNotFound,
  notConnectedToEspWifi,
  timeout,
  pzemSensorDisconnected,
  webSocketDisconnected,
  deviceRestarted,
  lampControlFailed,
  invalidSensorData,
  unknown,
}

/// User-friendly error model with actionable guidance.
class Esp32Exception implements Exception {
  const Esp32Exception({
    required this.type,
    required this.message,
    this.detail,
  });

  final Esp32ErrorType type;
  final String message;
  final String? detail;

  @override
  String toString() => detail == null ? message : '$message ($detail)';
}
