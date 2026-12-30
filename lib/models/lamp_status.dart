/// Represents a lamp/relay zone returned by `GET /api/lampu`.
class LampStatus {
  const LampStatus({
    required this.lampId,
    required this.lampName,
    required this.state,
    required this.relayStatus,
    required this.controlMode,
    this.key = 'saung',
    this.scheduleOn = '17:50',
    this.scheduleOff = '06:00',
  });

  final int lampId;
  final String key;
  final String lampName;
  final String state;
  final bool relayStatus;
  final String controlMode;
  final String scheduleOn;
  final String scheduleOff;

  bool get isOn => state.toUpperCase() == 'ON';
  bool get isAuto => controlMode.toLowerCase() == 'auto';

  LampStatus copyWith({
    int? lampId,
    String? key,
    String? lampName,
    String? state,
    bool? relayStatus,
    String? controlMode,
    String? scheduleOn,
    String? scheduleOff,
  }) {
    return LampStatus(
      lampId: lampId ?? this.lampId,
      key: key ?? this.key,
      lampName: lampName ?? this.lampName,
      state: state ?? this.state,
      relayStatus: relayStatus ?? this.relayStatus,
      controlMode: controlMode ?? this.controlMode,
      scheduleOn: scheduleOn ?? this.scheduleOn,
      scheduleOff: scheduleOff ?? this.scheduleOff,
    );
  }

  factory LampStatus.fromJson(Map<String, dynamic> json) {
    final lampId = _parseInt(json['lamp_id']);
    final lampName = json['lamp_name'];
    final state = json['state'];
    final relayStatus = json['relay_status'];
    final controlMode = json['control_mode'];

    if (lampId == null ||
        lampName is! String ||
        state is! String ||
        relayStatus is! bool ||
        controlMode is! String) {
      throw const FormatException('Data status lampu tidak valid atau null.');
    }

    final normalizedState = state.toUpperCase().trim();
    if (normalizedState != 'ON' && normalizedState != 'OFF') {
      throw const FormatException('Status lampu harus bernilai ON atau OFF.');
    }

    final rawKey = json['key'];
    final key = rawKey is String && rawKey.trim().isNotEmpty
        ? rawKey.trim().toLowerCase()
        : (lampId == 2 ? 'pendopo' : 'saung');

    return LampStatus(
      lampId: lampId,
      key: key,
      lampName: lampName,
      state: normalizedState,
      relayStatus: relayStatus,
      controlMode: controlMode,
      scheduleOn: json['schedule_on'] is String
          ? json['schedule_on'] as String
          : (key == 'pendopo' ? '18:00' : '17:50'),
      scheduleOff: json['schedule_off'] is String
          ? json['schedule_off'] as String
          : (key == 'pendopo' ? '05:30' : '06:00'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'lamp_id': lampId,
      'key': key,
      'lamp_name': lampName,
      'state': state,
      'relay_status': relayStatus,
      'control_mode': controlMode,
      'schedule_on': scheduleOn,
      'schedule_off': scheduleOff,
    };
  }

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }
}

/// Full Smart Saung lamp snapshot from `GET /api/lampu`, supporting both
/// single-lamp firmware and multi-zone (Saung + Pendopo + RTC) firmware.
class SmartSaungLampsSnapshot {
  const SmartSaungLampsSnapshot({
    required this.lamps,
    this.rtcTime,
  });

  final List<LampStatus> lamps;
  final String? rtcTime;

  factory SmartSaungLampsSnapshot.fromJson(Map<String, dynamic> json) {
    final rtcTime = json['rtc_time'] is String ? json['rtc_time'] as String : null;
    final rawLamps = json['lamps'];

    if (rawLamps is List && rawLamps.isNotEmpty) {
      final parsed = <LampStatus>[];
      for (final item in rawLamps) {
        if (item is Map<String, dynamic>) {
          parsed.add(LampStatus.fromJson(item));
        }
      }
      if (parsed.isNotEmpty) {
        return SmartSaungLampsSnapshot(lamps: parsed, rtcTime: rtcTime);
      }
    }

    // Fallback to single-lamp root payload
    return SmartSaungLampsSnapshot(
      lamps: [LampStatus.fromJson(json)],
      rtcTime: rtcTime,
    );
  }
}

/// Response returned by `POST /api/lampu`.
class LampControlResponse {
  const LampControlResponse({
    required this.success,
    required this.state,
    required this.message,
  });

  final bool success;
  final String state;
  final String message;

  factory LampControlResponse.fromJson(Map<String, dynamic> json) {
    final success = json['success'];
    final state = json['state'];
    final message = json['message'];

    if (success is! bool || state is! String) {
      throw const FormatException(
        'Respons kontrol lampu dari ESP32 tidak valid.',
      );
    }

    return LampControlResponse(
      success: success,
      state: state.toUpperCase().trim(),
      message: message is String && message.isNotEmpty
          ? message
          : (success ? 'Perintah berhasil' : 'Perintah gagal'),
    );
  }
}
