import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/app_error.dart';
import '../models/monitoring_data.dart';
import '../services/esp32_api_service.dart';
import '../services/websocket_service.dart';
import 'device_provider.dart';

/// Manages real-time electricity monitoring data via WebSocket (`ws://<ip>/ws`)
/// with automatic 2-second HTTP polling fallback (`GET /api/monitoring`).
class MonitoringProvider extends ChangeNotifier {
  static const int maxHistoryPoints = 30;
  static const Duration pollingInterval = Duration(seconds: 2);
  static const Duration staleThreshold = Duration(seconds: 6);

  DeviceProvider? _deviceProvider;
  Esp32ApiService? _boundApiService;
  Esp32WebSocketService? _boundWsService;
  bool _wasConnected = false;

  MonitoringData? _latestData;
  final List<MonitoringData> _history = <MonitoringData>[];
  WebSocketConnectionState _wsState = WebSocketConnectionState.disconnected;
  bool _isPollingActive = false;
  bool _isLoading = false;
  Esp32Exception? _error;
  DateTime? _lastUpdatedAt;
  bool _isStale = false;

  StreamSubscription<MonitoringData>? _wsDataSub;
  StreamSubscription<WebSocketConnectionState>? _wsStateSub;
  Timer? _pollingTimer;
  Timer? _staleCheckTimer;

  MonitoringData? get latestData => _latestData;
  List<MonitoringData> get history => List.unmodifiable(_history);
  WebSocketConnectionState get wsState => _wsState;
  bool get isWebSocketConnected =>
      _wsState == WebSocketConnectionState.connected;
  bool get isPollingActive => _isPollingActive;
  bool get isLoading => _isLoading;
  Esp32Exception? get error => _error;
  DateTime? get lastUpdatedAt => _lastUpdatedAt;

  /// True when data has not been updated recently or ESP32 is disconnected.
  bool get isStale {
    if (_latestData == null) return false;
    if (_deviceProvider != null && !_deviceProvider!.isConnected) return true;
    return _isStale;
  }

  /// Called by [ChangeNotifierProxyProvider] whenever [DeviceProvider] updates.
  void syncWithDevice(DeviceProvider deviceProvider) {
    _deviceProvider = deviceProvider;

    final servicesChanged =
        !identical(_boundApiService, deviceProvider.apiService) ||
            !identical(_boundWsService, deviceProvider.webSocketService);

    if (servicesChanged) {
      _detachStreams();
      _boundApiService = deviceProvider.apiService;
      _boundWsService = deviceProvider.webSocketService;
      _attachStreams();
    }

    final nowConnected = deviceProvider.isConnected;
    if (nowConnected && (!_wasConnected || servicesChanged)) {
      _wasConnected = true;
      _startMonitoring(deviceProvider.ipAddress);
    } else if (!nowConnected && _wasConnected) {
      _wasConnected = false;
      _stopMonitoring();
    }
  }

  void _attachStreams() {
    final ws = _boundWsService;
    if (ws == null) return;

    _wsDataSub = ws.monitoringStream.listen(
      _onDataReceived,
      onError: (_) {},
    );

    _wsStateSub = ws.stateStream.listen((state) {
      _wsState = state;
      if (state == WebSocketConnectionState.connected) {
        _stopHttpPolling();
      } else if (state == WebSocketConnectionState.unavailable &&
          (_deviceProvider?.isConnected ?? false)) {
        // WebSocket unsupported or dropped -> fallback to 2s HTTP polling
        _startHttpPolling();
      }
      notifyListeners();
    });
  }

  void _detachStreams() {
    _wsDataSub?.cancel();
    _wsDataSub = null;
    _wsStateSub?.cancel();
    _wsStateSub = null;
  }

  Future<void> _startMonitoring(String ipAddress) async {
    _error = null;
    _isLoading = _latestData == null;
    _startStaleMonitor();
    notifyListeners();

    // Fetch an immediate HTTP snapshot so the user sees data right away
    await fetchOnce();

    // Attempt WebSocket connection; if unavailable, state listener starts polling
    final ws = _boundWsService;
    if (ws != null && (_deviceProvider?.isConnected ?? false)) {
      await ws.connect(ipAddress);
      if (_wsState != WebSocketConnectionState.connected &&
          (_deviceProvider?.isConnected ?? false)) {
        _startHttpPolling();
      }
    }
  }

  Future<void> _stopMonitoring() async {
    _stopHttpPolling();
    await _boundWsService?.disconnect();
    _isLoading = false;
    _isStale = _latestData != null;
    notifyListeners();
  }

  void _startHttpPolling() {
    if (_pollingTimer != null && _pollingTimer!.isActive) return;
    _isPollingActive = true;
    _pollingTimer = Timer.periodic(pollingInterval, (_) {
      if (_deviceProvider?.isConnected ?? false) {
        fetchOnce();
      } else {
        _stopHttpPolling();
      }
    });
    notifyListeners();
  }

  void _stopHttpPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    if (_isPollingActive) {
      _isPollingActive = false;
      notifyListeners();
    }
  }

  void _startStaleMonitor() {
    _staleCheckTimer?.cancel();
    _staleCheckTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_lastUpdatedAt == null) return;
      final nowStale =
          DateTime.now().difference(_lastUpdatedAt!) > staleThreshold ||
              !(_deviceProvider?.isConnected ?? false);
      if (nowStale != _isStale) {
        _isStale = nowStale;
        notifyListeners();
      }
    });
  }

  /// Fetches a single monitoring snapshot via `GET /api/monitoring`.
  Future<void> fetchOnce() async {
    final api = _boundApiService;
    if (api == null) return;

    try {
      final data = await api.fetchMonitoringData();
      _onDataReceived(data);
    } on Esp32Exception catch (e) {
      _isLoading = false;
      _error = e;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _error = Esp32Exception(
        type: Esp32ErrorType.invalidSensorData,
        message: 'Gagal membaca data monitoring listrik.',
        detail: e.toString(),
      );
      notifyListeners();
    }
  }

  void _onDataReceived(MonitoringData data) {
    _latestData = data;
    _lastUpdatedAt = data.receivedAt;
    _isStale = false;
    _isLoading = false;
    _error = null;

    _history.add(data);
    if (_history.length > maxHistoryPoints) {
      _history.removeRange(0, _history.length - maxHistoryPoints);
    }
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _detachStreams();
    _pollingTimer?.cancel();
    _staleCheckTimer?.cancel();
    super.dispose();
  }
}
