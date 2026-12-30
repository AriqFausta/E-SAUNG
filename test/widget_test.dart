import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saung/main.dart';
import 'package:saung/models/device_status.dart';
import 'package:saung/models/lamp_status.dart';
import 'package:saung/models/monitoring_data.dart';
import 'package:saung/providers/device_provider.dart';
import 'package:saung/services/esp32_api_service.dart';
import 'package:saung/services/websocket_service.dart';

void main() {
  group('Model parsing & validation', () {
    test('DeviceStatus.fromJson parses valid ESP32 status', () {
      final status = DeviceStatus.fromJson({
        'device_id': 'SAUNG_ESP32_001',
        'device_name': 'Saung Monitor',
        'online': true,
        'wifi_ssid': 'SAUNG-IOT',
        'uptime': 3665,
        'sensor_status': 'connected',
        'firmware_version': '1.0.0',
      });

      expect(status.deviceId, 'SAUNG_ESP32_001');
      expect(status.deviceName, 'Saung Monitor');
      expect(status.online, isTrue);
      expect(status.isSensorConnected, isTrue);
      expect(status.formattedUptime, '1j 1m 5d');
    });

    test('MonitoringData.fromJson rejects null or invalid sensor fields', () {
      expect(
        () => MonitoringData.fromJson({
          'voltage': null,
          'current': 1.85,
          'power': 407.0,
          'energy': 8.42,
          'frequency': 50.0,
          'power_factor': 0.95,
          'timestamp': 1798610000,
        }),
        throwsFormatException,
      );

      final valid = MonitoringData.fromJson({
        'voltage': 220.4,
        'current': 1.85,
        'power': 407.0,
        'energy': 8.42,
        'frequency': 50.0,
        'power_factor': 0.95,
        'timestamp': 1798610000,
      });
      expect(valid.voltage, 220.4);
      expect(valid.powerFactor, 0.95);
    });

    test('LampStatus & LampControlResponse parse valid payloads', () {
      final lamp = LampStatus.fromJson({
        'lamp_id': 1,
        'lamp_name': 'Lampu Utama',
        'state': 'ON',
        'relay_status': true,
        'control_mode': 'manual',
      });
      expect(lamp.isOn, isTrue);

      final resp = LampControlResponse.fromJson({
        'success': true,
        'state': 'OFF',
        'message': 'Lampu berhasil dimatikan',
      });
      expect(resp.success, isTrue);
      expect(resp.state, 'OFF');

      final snapshot = SmartSaungLampsSnapshot.fromJson({
        'lamp_id': 1,
        'lamp_name': 'Lampu Saung',
        'state': 'ON',
        'relay_status': true,
        'control_mode': 'auto',
        'rtc_time': '18:05',
        'lamps': [
          {
            'lamp_id': 1,
            'key': 'saung',
            'lamp_name': 'Lampu Saung',
            'state': 'ON',
            'relay_status': true,
            'control_mode': 'auto',
            'schedule_on': '17:50',
            'schedule_off': '06:00',
          },
          {
            'lamp_id': 2,
            'key': 'pendopo',
            'lamp_name': 'Lampu Pendopo',
            'state': 'OFF',
            'relay_status': false,
            'control_mode': 'auto',
            'schedule_on': '18:00',
            'schedule_off': '05:30',
          },
        ],
      });
      expect(snapshot.lamps.length, 2);
      expect(snapshot.rtcTime, '18:05');
      expect(snapshot.lamps[1].lampName, 'Lampu Pendopo');
    });
  });

  group('SaungSmartMonitoringApp widget & integration tests', () {
    testWidgets('Navigates across all 4 screens with mock ESP32 services',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final sharedState = MockEsp32State();
      final mockApi = MockEsp32ApiService(sharedState: sharedState);
      final mockWs = MockWebSocketService(sharedState: sharedState);
      final deviceProvider = DeviceProvider(
        apiService: mockApi,
        webSocketService: mockWs,
      );

      await tester.pumpWidget(
        SaungSmartMonitoringApp(deviceProvider: deviceProvider),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Saung Smart Monitoring'), findsWidgets);
      expect(find.text('Tegangan'), findsOneWidget);

      // Navigate to Monitoring
      await tester.tap(find.text('Monitoring'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Grafik Tegangan (Voltage)'), findsOneWidget);

      // Navigate to Lamp Control
      await tester.tap(find.text('Lampu'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Lampu Saung'), findsWidgets);
      expect(find.text('Lampu Pendopo'), findsWidgets);

      // Navigate to Device Settings
      await tester.tap(find.text('Perangkat'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Save Device Configuration'), findsOneWidget);

      // Clean up timers before test ends
      await tester.pumpWidget(const SizedBox.shrink());
      await mockWs.disconnect();
      mockWs.dispose();
      mockApi.dispose();
    });
  });
}
