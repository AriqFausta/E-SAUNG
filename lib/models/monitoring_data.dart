/// Represents electrical readings from the PZEM sensor via `GET /api/monitoring`
/// or WebSocket `ws://<ip>/ws`.
class MonitoringData {
  const MonitoringData({
    required this.voltage,
    required this.current,
    required this.power,
    required this.energy,
    required this.frequency,
    required this.powerFactor,
    required this.timestamp,
    required this.receivedAt,
  });

  final double voltage;
  final double current;
  final double power;
  final double energy;
  final double frequency;
  final double powerFactor;
  final int timestamp;
  final DateTime receivedAt;

  /// Parses JSON payload and validates that all numeric electrical fields are
  /// present, non-null, finite, and within sane physical bounds.
  factory MonitoringData.fromJson(
    Map<String, dynamic> json, {
    DateTime? receivedAt,
  }) {
    final voltage = _parseValidDouble(json['voltage'], min: 0, max: 500);
    final current = _parseValidDouble(json['current'], min: 0, max: 200);
    final power = _parseValidDouble(json['power'], min: 0, max: 50000);
    final energy = _parseValidDouble(json['energy'], min: 0, max: 1000000);
    final frequency = _parseValidDouble(json['frequency'], min: 0, max: 100);
    final powerFactor = _parseValidDouble(json['power_factor'], min: 0, max: 1.0);
    final timestamp = _parseInt(json['timestamp']);

    if (voltage == null ||
        current == null ||
        power == null ||
        energy == null ||
        frequency == null ||
        powerFactor == null ||
        timestamp == null) {
      throw const FormatException(
        'Data sensor listrik tidak valid atau bernilai null.',
      );
    }

    return MonitoringData(
      voltage: voltage,
      current: current,
      power: power,
      energy: energy,
      frequency: frequency,
      powerFactor: powerFactor,
      timestamp: timestamp,
      receivedAt: receivedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'voltage': voltage,
      'current': current,
      'power': power,
      'energy': energy,
      'frequency': frequency,
      'power_factor': powerFactor,
      'timestamp': timestamp,
    };
  }

  static double? _parseValidDouble(
    dynamic value, {
    required double min,
    required double max,
  }) {
    double? parsed;
    if (value is num) {
      parsed = value.toDouble();
    } else if (value is String) {
      parsed = double.tryParse(value);
    }
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      return null;
    }
    if (parsed < min || parsed > max) {
      return null;
    }
    return parsed;
  }

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
