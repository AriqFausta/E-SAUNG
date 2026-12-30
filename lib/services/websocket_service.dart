import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/monitoring_data.dart';
import 'esp32_api_service.dart';

/// Connection state of the ESP32 WebSocket stream.
enum WebSocketConnectionState {
  disconnected,
  connecting,
  connected,
  unavailable,
}

/// Contract for receiving real-time monitoring updates via WebSocket.
abstract class Esp32WebSocketService {
  Stream<MonitoringData> get monitoringStream;
  Stream<WebSocketConnectionState> get stateStream;
  WebSocketConnectionState get currentState;

  Future<void> connect(String ipAddress);
  Future<void> disconnect();
  void dispose();
}

/// Real WebSocket client connecting to `ws://<ip>/ws`.
class RealWebSocketService implements Esp32WebSocketService {
  final StreamController<MonitoringData> _monitoringController =
      StreamController<MonitoringData>.broadcast();
  final StreamController<WebSocketConnectionState> _stateController =
      StreamController<WebSocketConnectionState>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  WebSocketConnectionState _currentState = WebSocketConnectionState.disconnected;

  @override
  Stream<MonitoringData> get monitoringStream => _monitoringController.stream;

  @override
  Stream<WebSocketConnectionState> get stateStream => _stateController.stream;

  @override
  WebSocketConnectionState get currentState => _currentState;

  void _setState(WebSocketConnectionState state) {
    _currentState = state;
    if (!_stateController.isClosed) {
      _stateController.add(state);
    }
  }

  @override
  Future<void> connect(String ipAddress) async {
    await disconnect();
    _setState(WebSocketConnectionState.connecting);

    final uri = Uri.parse('ws://${ipAddress.trim()}/ws');
    try {
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;

      await channel.ready.timeout(const Duration(seconds: 3));
      _setState(WebSocketConnectionState.connected);

      _subscription = channel.stream.listen(
        (dynamic message) {
          if (message is! String) return;
          try {
            final decoded = jsonDecode(message);
            if (decoded is Map<String, dynamic>) {
              final data = MonitoringData.fromJson(decoded);
              if (!_monitoringController.isClosed) {
                _monitoringController.add(data);
              }
            }
          } catch (_) {
            // Ignore malformed non-monitoring frames on shared WS channel.
          }
        },
        onError: (_) {
          _setState(WebSocketConnectionState.unavailable);
        },
        onDone: () {
          if (_currentState != WebSocketConnectionState.disconnected) {
            _setState(WebSocketConnectionState.unavailable);
          }
        },
        cancelOnError: true,
      );
    } catch (_) {
      await _cleanupChannel();
      _setState(WebSocketConnectionState.unavailable);
    }
  }

  Future<void> _cleanupChannel() async {
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
  }

  @override
  Future<void> disconnect() async {
    await _cleanupChannel();
    _setState(WebSocketConnectionState.disconnected);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _channel?.sink.close();
    _monitoringController.close();
    _stateController.close();
  }
}

/// Mock WebSocket stream emitting simulated [MonitoringData] every 2 seconds.
class MockWebSocketService implements Esp32WebSocketService {
  MockWebSocketService({MockEsp32State? sharedState})
      : _state = sharedState ?? MockEsp32State();

  final MockEsp32State _state;
  final StreamController<MonitoringData> _monitoringController =
      StreamController<MonitoringData>.broadcast();
  final StreamController<WebSocketConnectionState> _stateController =
      StreamController<WebSocketConnectionState>.broadcast();

  Timer? _timer;
  WebSocketConnectionState _currentState = WebSocketConnectionState.disconnected;

  @override
  Stream<MonitoringData> get monitoringStream => _monitoringController.stream;

  @override
  Stream<WebSocketConnectionState> get stateStream => _stateController.stream;

  @override
  WebSocketConnectionState get currentState => _currentState;

  void _setState(WebSocketConnectionState state) {
    _currentState = state;
    if (!_stateController.isClosed) {
      _stateController.add(state);
    }
  }

  @override
  Future<void> connect(String ipAddress) async {
    await disconnect();
    _setState(WebSocketConnectionState.connecting);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _setState(WebSocketConnectionState.connected);

    _monitoringController.add(_state.nextReading());
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!_monitoringController.isClosed) {
        _monitoringController.add(_state.nextReading());
      }
    });
  }

  @override
  Future<void> disconnect() async {
    _timer?.cancel();
    _timer = null;
    _setState(WebSocketConnectionState.disconnected);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _monitoringController.close();
    _stateController.close();
  }
}
