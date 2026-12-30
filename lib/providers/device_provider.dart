import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/app_error.dart';
import '../models/device_status.dart';
import '../services/connection_service.dart';
import '../services/esp32_api_service.dart';
import '../services/storage_service.dart';
import '../services/websocket_service.dart';

/// Manages ESP32 device configuration, reachability, health checks, and
/// automatic reconnection.
class DeviceProvider extends ChangeNotifier {
  DeviceProvider({
    StorageService? storageService,
    Esp32ApiService? apiService,
    Esp32WebSocketService? webSocketService,
  }) : _storageService = storageService ?? StorageService() {
    _customApiService = apiService;
    _customWebSocketService = webSocketService;
    _buildServices();
  }

  final StorageService _storageService;
  Esp32ApiService? _customApiService;
  Esp32WebSocketService? _customWebSocketService;

  late Esp32ApiService _apiService;
  late Esp32WebSocketService _webSocketService;
  late ConnectionService _connectionService;
  final MockEsp32State _mockState = MockEsp32State();

  String _ipAddress = StorageService.defaultIpAddress;
  String _wifiSsid = StorageService.defaultWifiSsid;
  bool _mockMode = false;

  Esp32ConnectionState _connectionState = Esp32ConnectionState.disconnected;
  DeviceStatus? _deviceStatus;
  Esp32Exception? _error;
  bool _isTestingConnection = false;
  bool _deviceRestartedRecently = false;
  bool _initialized = false;

  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;

  static const Duration _reconnectInterval = Duration(seconds: 5);
  static const Duration _heartbeatInterval = Duration(seconds: 10);

  String get ipAddress => _ipAddress;
  String get wifiSsid => _wifiSsid;
  bool get mockMode => _mockMode;
  String get baseUrl => _apiService.baseUrl;
  String get webSocketUrl => 'ws://$_ipAddress/ws';

  Esp32ConnectionState get connectionState => _connectionState;
  bool get isConnected => _connectionState == Esp32ConnectionState.connected;
  bool get isConnecting =>
      _connectionState == Esp32ConnectionState.connecting ||
      _connectionState == Esp32ConnectionState.reconnecting;
  DeviceStatus? get deviceStatus => _deviceStatus;
  Esp32Exception? get error => _error;
  bool get isTestingConnection => _isTestingConnection;
  bool get deviceRestartedRecently => _deviceRestartedRecently;
  bool get isInitialized => _initialized;

  Esp32ApiService get apiService => _apiService;
  Esp32WebSocketService get webSocketService => _webSocketService;

  void _buildServices() {
    if (_customApiService != null && _customWebSocketService != null) {
      _apiService = _customApiService!;
      _webSocketService = _customWebSocketService!;
    } else if (_mockMode) {
      _apiService = MockEsp32ApiService(
        ipAddress: _ipAddress,
        sharedState: _mockState,
      );
      _webSocketService = MockWebSocketService(sharedState: _mockState);
    } else {
      _apiService = HttpEsp32ApiService(ipAddress: _ipAddress);
      _webSocketService = RealWebSocketService();
    }
    _connectionService = ConnectionService(apiService: _apiService);
  }

  /// Loads saved settings and performs the initial connection check.
  Future<void> initialize() async {
    if (_initialized) return;
    _ipAddress = await _storageService.getIpAddress();
    _wifiSsid = await _storageService.getWifiSsid();
    _mockMode = await _storageService.getMockMode();
    _buildServices();
    _initialized = true;
    notifyListeners();
    await connect();
  }

  /// Attempts to connect to `/api/status` and starts heartbeat or reconnect loop.
  Future<bool> connect({bool isReconnect = false}) async {
    _reconnectTimer?.cancel();
    _connectionState = isReconnect
        ? Esp32ConnectionState.reconnecting
        : Esp32ConnectionState.connecting;
    if (!isReconnect) {
      _error = null;
    }
    notifyListeners();

    try {
      final result = await _connectionService.checkDeviceStatus();
      _deviceStatus = result.status;
      _deviceRestartedRecently = result.restarted;
      _connectionState = Esp32ConnectionState.connected;

      if (!result.status.isSensorConnected) {
        _error = const Esp32Exception(
          type: Esp32ErrorType.pzemSensorDisconnected,
          message:
              'Sensor listrik PZEM-004T tidak terdeteksi oleh ESP32. Periksa kabel UART/daya sensor.',
        );
      } else {
        _error = null;
      }

      _startHeartbeat();
      notifyListeners();
      return true;
    } on Esp32Exception catch (e) {
      _handleDisconnect(e);
      return false;
    } catch (e) {
      _handleDisconnect(
        Esp32Exception(
          type: Esp32ErrorType.unknown,
          message: 'Terjadi kesalahan saat menghubungi ESP32.',
          detail: e.toString(),
        ),
      );
      return false;
    }
  }

  /// Manually tests connection to `/api/status` without altering saved config.
  Future<bool> testConnection({String? overrideIp}) async {
    _isTestingConnection = true;
    notifyListeners();

    final targetIp = (overrideIp ?? _ipAddress).trim();
    final testService = _mockMode
        ? MockEsp32ApiService(ipAddress: targetIp, sharedState: _mockState)
        : HttpEsp32ApiService(ipAddress: targetIp);

    try {
      final status = await testService.fetchDeviceStatus();
      if (!status.online) {
        _error = const Esp32Exception(
          type: Esp32ErrorType.deviceNotFound,
          message: 'ESP32 merespons namun berstatus offline.',
        );
        return false;
      }
      _deviceStatus = status;
      _error = status.isSensorConnected
          ? null
          : const Esp32Exception(
              type: Esp32ErrorType.pzemSensorDisconnected,
              message: 'ESP32 terhubung, tetapi sensor PZEM tidak terdeteksi.',
            );
      return true;
    } on Esp32Exception catch (e) {
      _error = e;
      return false;
    } finally {
      if (_customApiService == null) {
        testService.dispose();
      }
      _isTestingConnection = false;
      notifyListeners();
    }
  }

  /// Saves IP address, Wi-Fi SSID, and mock mode preference, then reconnects.
  Future<void> saveConfiguration({
    required String ipAddress,
    required String wifiSsid,
    required bool mockMode,
  }) async {
    final cleanedIp = ipAddress.trim();
    final cleanedSsid = wifiSsid.trim();

    await _storageService.saveIpAddress(cleanedIp);
    await _storageService.saveWifiSsid(cleanedSsid);
    await _storageService.saveMockMode(mockMode);

    final modeChanged = _mockMode != mockMode;
    _ipAddress = cleanedIp;
    _wifiSsid = cleanedSsid;
    _mockMode = mockMode;

    if (modeChanged && _customApiService == null) {
      _stopTimers();
      await _webSocketService.disconnect();
      _webSocketService.dispose();
      _apiService.dispose();
      _buildServices();
    } else {
      _apiService.updateHost(_ipAddress);
      _connectionService.resetUptimeTracking();
    }

    _deviceStatus = null;
    _deviceRestartedRecently = false;
    notifyListeners();
    await connect();
  }

  Future<void> reconnect() async {
    _stopTimers();
    _connectionService.resetUptimeTracking();
    await connect();
  }

  void dismissRestartBanner() {
    if (_deviceRestartedRecently) {
      _deviceRestartedRecently = false;
      notifyListeners();
    }
  }

  void _handleDisconnect(Esp32Exception exception) {
    _heartbeatTimer?.cancel();
    _connectionState = Esp32ConnectionState.disconnected;
    _error = exception;
    notifyListeners();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(_reconnectInterval, () {
      if (_connectionState == Esp32ConnectionState.disconnected) {
        connect(isReconnect: true);
      }
    });
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) async {
      if (_connectionState != Esp32ConnectionState.connected) return;
      try {
        final result = await _connectionService.checkDeviceStatus();
        _deviceStatus = result.status;
        if (result.restarted) {
          _deviceRestartedRecently = true;
        }
        if (!result.status.isSensorConnected) {
          _error = const Esp32Exception(
            type: Esp32ErrorType.pzemSensorDisconnected,
            message:
                'Sensor PZEM tidak terdeteksi. Periksa koneksi modul sensor pada ESP32.',
          );
        } else if (_error?.type == Esp32ErrorType.pzemSensorDisconnected) {
          _error = null;
        }
        notifyListeners();
      } on Esp32Exception catch (e) {
        _handleDisconnect(e);
      }
    });
  }

  void _stopTimers() {
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
  }

  @override
  void dispose() {
    _stopTimers();
    if (_customWebSocketService == null) {
      _webSocketService.dispose();
    }
    if (_customApiService == null) {
      _apiService.dispose();
    }
    super.dispose();
  }
}
