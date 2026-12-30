import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/device_provider.dart';
import '../providers/lamp_provider.dart';
import '../providers/monitoring_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/connection_badge.dart';
import '../widgets/monitoring_card.dart';
import '../widgets/stale_data_banner.dart';

/// Page 1: Dashboard summarizing ESP32 status, key electrical metrics,
/// lamp state, and electricity usage summary.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onNavigateToTab,
  });

  final ValueChanged<int> onNavigateToTab;

  @override
  Widget build(BuildContext context) {
    final device = context.watch<DeviceProvider>();
    final monitoring = context.watch<MonitoringProvider>();
    final lamp = context.watch<LampProvider>();

    final data = monitoring.latestData;
    final isStale = monitoring.isStale;
    final timeFormat = DateFormat('HH:mm:ss');

    return RefreshIndicator(
      onRefresh: () async {
        await device.reconnect();
        if (device.isConnected) {
          await Future.wait([
            monitoring.fetchOnce(),
            lamp.fetchLampStatus(),
          ]);
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header Card: App Name, Device Name, and Connection Status
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.navyPrimary, AppTheme.navySecondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Saung Smart Monitoring',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            device.deviceStatus?.deviceName ??
                                'Saung Monitor (${device.ipAddress})',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConnectionBadge(
                      state: device.connectionState,
                      isMockMode: device.mockMode,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _HeaderChip(
                      icon: Icons.router_rounded,
                      label: 'Wi-Fi: ${device.deviceStatus?.wifiSsid ?? device.wifiSsid}',
                    ),
                    _HeaderChip(
                      icon: monitoring.isWebSocketConnected
                          ? Icons.bolt_rounded
                          : Icons.sync_rounded,
                      label: monitoring.isWebSocketConnected
                          ? 'Real-time WebSocket'
                          : (monitoring.isPollingActive
                              ? 'HTTP Polling 2s'
                              : 'Standby'),
                    ),
                    if (monitoring.lastUpdatedAt != null)
                      _HeaderChip(
                        icon: Icons.access_time_rounded,
                        label: 'Update: ${timeFormat.format(monitoring.lastUpdatedAt!)}',
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Error / Stale / Restart Alert Banner
          StatusAlertBanner(
            error: device.error ?? monitoring.error,
            isStale: isStale,
            deviceRestarted: device.deviceRestartedRecently,
            onRetry: () => device.reconnect(),
            onDismissRestart: device.dismissRestartBanner,
          ),
          if (device.error != null ||
              monitoring.error != null ||
              isStale ||
              device.deviceRestartedRecently)
            const SizedBox(height: 14),

          // Primary 4 Electrical Cards (Voltage, Current, Power, Energy)
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 720 ? 4 : 2;
              return GridView.count(
                crossAxisCount: crossAxisCount,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: constraints.maxWidth >= 720 ? 1.15 : 1.18,
                children: [
                  MonitoringCard(
                    title: 'Tegangan',
                    value: data == null ? '--' : data.voltage.toStringAsFixed(1),
                    unit: 'V',
                    icon: Icons.electric_bolt_rounded,
                    accentColor: AppTheme.navyPrimary,
                    isStale: isStale,
                    subtitle: 'Tegangan AC',
                  ),
                  MonitoringCard(
                    title: 'Arus Listrik',
                    value: data == null ? '--' : data.current.toStringAsFixed(2),
                    unit: 'A',
                    icon: Icons.waves_rounded,
                    accentColor: AppTheme.navySecondary,
                    isStale: isStale,
                    subtitle: 'Beban saat ini',
                  ),
                  MonitoringCard(
                    title: 'Daya Aktif',
                    value: data == null ? '--' : data.power.toStringAsFixed(1),
                    unit: 'W',
                    icon: Icons.speed_rounded,
                    accentColor: AppTheme.greenAccent,
                    isStale: isStale,
                    subtitle: 'Konsumsi real-time',
                  ),
                  MonitoringCard(
                    title: 'Total Energi',
                    value: data == null ? '--' : data.energy.toStringAsFixed(2),
                    unit: 'kWh',
                    icon: Icons.energy_savings_leaf_rounded,
                    accentColor: AppTheme.greenAccent,
                    isStale: isStale,
                    subtitle: 'Akumulasi kWh',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Lamp Status Summary Card (Saung & Pendopo)
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onNavigateToTab(2),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              lamp.isOn
                                  ? Icons.lightbulb_rounded
                                  : Icons.lightbulb_outline_rounded,
                              color: lamp.isOn
                                  ? AppTheme.greenAccent
                                  : AppTheme.textSecondary,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Status Lampu & Jadwal',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            if (lamp.rtcTime != null)
                              Text(
                                'RTC ${lamp.rtcTime}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppTheme.textSecondary,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    if (lamp.lamps.isEmpty)
                      const Text(
                        'Status lampu belum tersedia',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      )
                    else
                      for (var i = 0; i < lamp.lamps.length; i++) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lamp.lamps[i].lampName,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Mode ${lamp.lamps[i].controlMode.toUpperCase()} • Jadwal ${lamp.lamps[i].scheduleOn} - ${lamp.lamps[i].scheduleOff}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: lamp.lamps[i].isOn
                                    ? AppTheme.greenAccent
                                    : AppTheme.surfaceBackground,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                lamp.lamps[i].state,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: lamp.lamps[i].isOn
                                      ? Colors.white
                                      : AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (i < lamp.lamps.length - 1)
                          const SizedBox(height: 12),
                      ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Electricity Usage Summary Card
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
                        'Ringkasan Penggunaan Listrik',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      TextButton(
                        onPressed: () => onNavigateToTab(1),
                        child: const Text('Lihat Grafik'),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  _SummaryRow(
                    label: 'Frekuensi Jaringan',
                    value: data == null
                        ? '--'
                        : '${data.frequency.toStringAsFixed(1)} Hz',
                  ),
                  const SizedBox(height: 10),
                  _SummaryRow(
                    label: 'Faktor Daya (Power Factor)',
                    value:
                        data == null ? '--' : data.powerFactor.toStringAsFixed(2),
                  ),
                  const SizedBox(height: 10),
                  _SummaryRow(
                    label: 'Status Sensor PZEM',
                    value: device.deviceStatus == null
                        ? '--'
                        : (device.deviceStatus!.isSensorConnected
                            ? 'Terhubung'
                            : 'Tidak Terdeteksi'),
                    valueColor: device.deviceStatus?.isSensorConnected == true
                        ? AppTheme.greenAccent
                        : AppTheme.warningAmber,
                  ),
                  const SizedBox(height: 10),
                  _SummaryRow(
                    label: 'Kondisi Beban Saung',
                    value: _loadStatusText(data?.power),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _loadStatusText(double? power) {
    if (power == null) return 'Menunggu data';
    if (power < 50) return 'Beban Ringan (Siaga)';
    if (power < 500) return 'Beban Normal';
    return 'Beban Tinggi';
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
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
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
