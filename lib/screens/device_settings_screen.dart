import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/device_provider.dart';
import '../services/connection_service.dart';
import '../theme/app_theme.dart';
import '../widgets/connection_badge.dart';
import '../widgets/stale_data_banner.dart';

/// Page 4: Device Settings for viewing ESP32 diagnostics and editing local IP / SSID.
class DeviceSettingsScreen extends StatefulWidget {
  const DeviceSettingsScreen({super.key});

  @override
  State<DeviceSettingsScreen> createState() => _DeviceSettingsScreenState();
}

class _DeviceSettingsScreenState extends State<DeviceSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _ipController;
  late TextEditingController _ssidController;
  bool _mockMode = false;
  bool _controllersInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final device = context.read<DeviceProvider>();
    if (!_controllersInitialized) {
      _ipController = TextEditingController(text: device.ipAddress);
      _ssidController = TextEditingController(text: device.wifiSsid);
      _mockMode = device.mockMode;
      _controllersInitialized = true;
    }
  }

  @override
  void dispose() {
    _ipController.dispose();
    _ssidController.dispose();
    super.dispose();
  }

  String? _validateIp(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'IP Address tidak boleh kosong.';

    final hostPort = text.split(':');
    if (hostPort.length > 2) {
      return 'Format IP tidak valid (contoh: 192.168.4.1 atau 10.0.2.2:8180).';
    }
    if (hostPort.length == 2) {
      final port = int.tryParse(hostPort[1]);
      if (port == null || port < 1 || port > 65535) {
        return 'Port harus bernilai 1–65535.';
      }
    }

    final parts = hostPort[0].split('.');
    if (parts.length != 4) {
      return 'Format IP tidak valid (contoh: 192.168.4.1).';
    }
    for (final part in parts) {
      final numPart = int.tryParse(part);
      if (numPart == null || numPart < 0 || numPart > 255) {
        return 'Setiap oktet IP harus bernilai 0–255.';
      }
    }
    return null;
  }

  Future<void> _onTestConnection(DeviceProvider device) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await device.testConnection(overrideIp: _ipController.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Koneksi ke ESP32 (${_ipController.text.trim()}) berhasil!'
              : (device.error?.message ?? 'Gagal terhubung ke ESP32.'),
        ),
        backgroundColor: ok ? AppTheme.greenAccent : AppTheme.errorRed,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _onSaveConfig(DeviceProvider device) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await device.saveConfiguration(
      ipAddress: _ipController.text.trim(),
      wifiSsid: _ssidController.text.trim().isEmpty
          ? 'SAUNG-IOT'
          : _ssidController.text.trim(),
      mockMode: _mockMode,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Konfigurasi perangkat berhasil disimpan.'),
        backgroundColor: AppTheme.navyPrimary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final device = context.watch<DeviceProvider>();
    final status = device.deviceStatus;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StatusAlertBanner(
          error: device.error,
          deviceRestarted: device.deviceRestartedRecently,
          onRetry: device.reconnect,
          onDismissRestart: device.dismissRestartBanner,
        ),
        if (device.error != null || device.deviceRestartedRecently)
          const SizedBox(height: 14),

        // Device Diagnostics Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Informasi Perangkat ESP32',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    ConnectionBadge(
                      state: device.connectionState,
                      isMockMode: device.mockMode,
                    ),
                  ],
                ),
                const Divider(height: 22),
                _SettingRow(
                  label: 'Device ID',
                  value: status?.deviceId ?? '--',
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  label: 'Device Name',
                  value: status?.deviceName ?? '--',
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  label: 'IP Address',
                  value: device.ipAddress,
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  label: 'Wi-Fi SSID',
                  value: status?.wifiSsid ?? device.wifiSsid,
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  label: 'Firmware Version',
                  value: status?.firmwareVersion ?? '--',
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  label: 'Sensor Status',
                  value: status?.sensorStatus ?? '--',
                  valueColor: status?.isSensorConnected == true
                      ? AppTheme.greenAccent
                      : AppTheme.warningAmber,
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  label: 'Uptime',
                  value: status?.formattedUptime ?? '--',
                ),
                const SizedBox(height: 10),
                _SettingRow(
                  label: 'Connection Status',
                  value: _connectionLabel(device.connectionState),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Editable Configuration Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Konfigurasi Koneksi Lokal',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pastikan HP terhubung ke Wi-Fi Access Point ESP32 (default: SAUNG-IOT) tanpa perlu koneksi internet.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _ipController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'IP Address ESP32',
                      hintText: '192.168.4.1',
                      prefixIcon: Icon(Icons.lan_rounded),
                    ),
                    validator: _validateIp,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _ssidController,
                    decoration: const InputDecoration(
                      labelText: 'Wi-Fi SSID Target',
                      hintText: 'SAUNG-IOT',
                      prefixIcon: Icon(Icons.wifi_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Mode Simulasi (Mock Data)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Aktifkan untuk menguji UI tanpa perangkat keras ESP32.',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _mockMode,
                    activeThumbColor: AppTheme.greenAccent,
                    onChanged: (val) => setState(() => _mockMode = val),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: device.isTestingConnection
                              ? null
                              : () => _onTestConnection(device),
                          icon: device.isTestingConnection
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.network_check_rounded),
                          label: const Text('Test Connection'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              device.isConnecting ? null : device.reconnect,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reconnect'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _onSaveConfig(device),
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('Save Device Configuration'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _connectionLabel(Esp32ConnectionState state) {
    return switch (state) {
      Esp32ConnectionState.connected => 'Connected',
      Esp32ConnectionState.connecting => 'Connecting',
      Esp32ConnectionState.reconnecting => 'Reconnecting',
      Esp32ConnectionState.disconnected => 'Disconnected',
    };
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
