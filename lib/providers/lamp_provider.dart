import 'package:material_ui/material_ui.dart';

import '../models/app_error.dart';
import '../models/lamp_status.dart';
import '../services/esp32_api_service.dart';
import 'device_provider.dart';

/// Manages Smart Saung lamps (`GET /api/lampu`), ON/OFF control, AUTO/MANUAL mode,
/// schedule updates, and RTC time synchronization (`POST /api/lampu`).
class LampProvider extends ChangeNotifier {
  DeviceProvider? _deviceProvider;
  Esp32ApiService? _boundApiService;
  bool _wasConnected = false;

  List<LampStatus> _lamps = const [];
  String? _rtcTime;
  bool _isLoading = false;
  String? _activeCommandKey;
  Esp32Exception? _error;
  String? _lastActionMessage;

  List<LampStatus> get lamps => _lamps;
  LampStatus? get lampStatus => _lamps.isNotEmpty ? _lamps.first : null;
  String? get rtcTime => _rtcTime;
  bool get isOn => _lamps.any((lamp) => lamp.isOn);
  bool get isLoading => _isLoading;
  bool get isSendingCommand => _activeCommandKey != null;
  String? get activeCommandKey => _activeCommandKey;
  Esp32Exception? get error => _error;
  String? get lastActionMessage => _lastActionMessage;

  void syncWithDevice(DeviceProvider deviceProvider) {
    _deviceProvider = deviceProvider;
    final serviceChanged =
        !identical(_boundApiService, deviceProvider.apiService);
    _boundApiService = deviceProvider.apiService;

    final nowConnected = deviceProvider.isConnected;
    if (nowConnected && (!_wasConnected || serviceChanged)) {
      _wasConnected = true;
      fetchLampStatus();
    } else if (!nowConnected && _wasConnected) {
      _wasConnected = false;
      _activeCommandKey = null;
      notifyListeners();
    }
  }

  /// Synchronizes all lamps, schedules, and RTC time from ESP32 `GET /api/lampu`.
  Future<void> fetchLampStatus() async {
    final api = _boundApiService;
    if (api == null || !(_deviceProvider?.isConnected ?? false)) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final snapshot = await api.fetchLampsSnapshot();
      _lamps = snapshot.lamps;
      _rtcTime = snapshot.rtcTime;
      _error = null;
    } on Esp32Exception catch (e) {
      _error = e;
    } catch (e) {
      _error = Esp32Exception(
        type: Esp32ErrorType.lampControlFailed,
        message: 'Gagal memuat status lampu dari ESP32.',
        detail: e.toString(),
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> setLampState(
    String targetState, {
    String lampKey = 'saung',
  }) {
    return _runLampCommand(
      commandKey: lampKey,
      action: (api) => api.setLampState(targetState, lampKey: lampKey),
    );
  }

  Future<bool> setLampMode(
    String mode, {
    required String lampKey,
  }) {
    return _runLampCommand(
      commandKey: lampKey,
      action: (api) => api.setLampMode(mode, lampKey: lampKey),
    );
  }

  Future<bool> setLampSchedule({
    required String lampKey,
    required String scheduleOn,
    required String scheduleOff,
  }) {
    return _runLampCommand(
      commandKey: lampKey,
      action: (api) => api.setLampSchedule(
        lampKey: lampKey,
        scheduleOn: scheduleOn,
        scheduleOff: scheduleOff,
      ),
    );
  }

  Future<bool> syncRtcTime() {
    return _runLampCommand(
      commandKey: 'rtc',
      action: (api) => api.syncRtcTime(DateTime.now()),
    );
  }

  Future<bool> _runLampCommand({
    required String commandKey,
    required Future<LampControlResponse> Function(Esp32ApiService api) action,
  }) async {
    if (_activeCommandKey != null) return false;

    final api = _boundApiService;
    if (api == null || !(_deviceProvider?.isConnected ?? false)) {
      _error = const Esp32Exception(
        type: Esp32ErrorType.deviceNotFound,
        message: 'ESP32 tidak terhubung. Tidak dapat mengirim perintah.',
      );
      notifyListeners();
      return false;
    }

    _activeCommandKey = commandKey;
    _error = null;
    _lastActionMessage = null;
    notifyListeners();

    try {
      final response = await action(api);
      _lastActionMessage = response.message;

      // Re-sync full state from ESP32 after confirmation
      try {
        final snapshot = await api.fetchLampsSnapshot();
        _lamps = snapshot.lamps;
        _rtcTime = snapshot.rtcTime;
      } catch (_) {
        // Keep previous snapshot if follow-up GET fails
      }
      _error = null;
      return true;
    } on Esp32Exception catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = Esp32Exception(
        type: Esp32ErrorType.lampControlFailed,
        message: 'Perintah gagal dikirim ke ESP32.',
        detail: e.toString(),
      );
      return false;
    } finally {
      _activeCommandKey = null;
      notifyListeners();
    }
  }

  void clearMessages() {
    _error = null;
    _lastActionMessage = null;
    notifyListeners();
  }
}
