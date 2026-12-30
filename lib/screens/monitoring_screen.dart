import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/device_provider.dart';
import '../providers/monitoring_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/monitoring_chart.dart';
import '../widgets/stale_data_banner.dart';

/// Page 2: Detailed real-time electricity monitoring with FL Chart graphs.
class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final device = context.watch<DeviceProvider>();
    final monitoring = context.watch<MonitoringProvider>();
    final data = monitoring.latestData;
    final history = monitoring.history;
    final timeFormat = DateFormat('HH:mm:ss');

    return RefreshIndicator(
      onRefresh: monitoring.fetchOnce,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header status & last updated timestamp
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
                        'Pengukuran Terkini',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: monitoring.isStale
                              ? AppTheme.warningAmberLight
                              : AppTheme.greenAccentLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          monitoring.isStale
                              ? 'Stale'
                              : (monitoring.isWebSocketConnected
                                  ? 'WebSocket Live'
                                  : 'Polling 2s'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: monitoring.isStale
                                ? AppTheme.warningAmber
                                : AppTheme.greenAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    monitoring.lastUpdatedAt == null
                        ? 'Pengambilan data terakhir: Belum ada data'
                        : 'Pengambilan data terakhir: ${timeFormat.format(monitoring.lastUpdatedAt!)} (${history.length}/${MonitoringProvider.maxHistoryPoints} titik)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _MetricPill(
                        label: 'Tegangan',
                        value: data == null
                            ? '-- V'
                            : '${data.voltage.toStringAsFixed(1)} V',
                      ),
                      _MetricPill(
                        label: 'Arus',
                        value: data == null
                            ? '-- A'
                            : '${data.current.toStringAsFixed(2)} A',
                      ),
                      _MetricPill(
                        label: 'Daya',
                        value: data == null
                            ? '-- W'
                            : '${data.power.toStringAsFixed(1)} W',
                      ),
                      _MetricPill(
                        label: 'Energi',
                        value: data == null
                            ? '-- kWh'
                            : '${data.energy.toStringAsFixed(3)} kWh',
                      ),
                      _MetricPill(
                        label: 'Frekuensi',
                        value: data == null
                            ? '-- Hz'
                            : '${data.frequency.toStringAsFixed(1)} Hz',
                      ),
                      _MetricPill(
                        label: 'Power Factor',
                        value: data == null
                            ? '--'
                            : data.powerFactor.toStringAsFixed(2),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          StatusAlertBanner(
            error: device.error ?? monitoring.error,
            isStale: monitoring.isStale,
            deviceRestarted: device.deviceRestartedRecently,
            onRetry: device.reconnect,
            onDismissRestart: device.dismissRestartBanner,
          ),
          if (device.error != null ||
              monitoring.error != null ||
              monitoring.isStale ||
              device.deviceRestartedRecently)
            const SizedBox(height: 14),

          // 4 FL Chart graphs
          MonitoringChart(
            title: 'Grafik Tegangan (Voltage)',
            unit: 'V',
            currentValue: data?.voltage,
            values: history.map((e) => e.voltage).toList(),
            lineColor: AppTheme.navyPrimary,
            fractionDigits: 1,
          ),
          const SizedBox(height: 12),
          MonitoringChart(
            title: 'Grafik Arus (Current)',
            unit: 'A',
            currentValue: data?.current,
            values: history.map((e) => e.current).toList(),
            lineColor: AppTheme.navySecondary,
            fractionDigits: 2,
          ),
          const SizedBox(height: 12),
          MonitoringChart(
            title: 'Grafik Daya Aktif (Power)',
            unit: 'W',
            currentValue: data?.power,
            values: history.map((e) => e.power).toList(),
            lineColor: AppTheme.greenAccent,
            fractionDigits: 1,
          ),
          const SizedBox(height: 12),
          MonitoringChart(
            title: 'Grafik Konsumsi Energi (Energy)',
            unit: 'kWh',
            currentValue: data?.energy,
            values: history.map((e) => e.energy).toList(),
            lineColor: const Color(0xFF0D9488),
            fractionDigits: 3,
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
