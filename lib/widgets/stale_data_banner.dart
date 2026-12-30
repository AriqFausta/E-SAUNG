import 'package:material_ui/material_ui.dart';

import '../models/app_error.dart';
import '../theme/app_theme.dart';

/// Displays connection errors, PZEM sensor warnings, ESP32 restart notices,
/// or stale-data alerts in a consistent Material 3 banner.
class StatusAlertBanner extends StatelessWidget {
  const StatusAlertBanner({
    super.key,
    this.error,
    this.isStale = false,
    this.deviceRestarted = false,
    this.onRetry,
    this.onDismissRestart,
  });

  final Esp32Exception? error;
  final bool isStale;
  final bool deviceRestarted;
  final VoidCallback? onRetry;
  final VoidCallback? onDismissRestart;

  @override
  Widget build(BuildContext context) {
    final banners = <Widget>[];

    if (error != null) {
      final isWarning = error!.type == Esp32ErrorType.pzemSensorDisconnected ||
          error!.type == Esp32ErrorType.webSocketDisconnected;
      banners.add(
        _BannerCard(
          icon: isWarning
              ? Icons.warning_amber_rounded
              : Icons.error_outline_rounded,
          backgroundColor:
              isWarning ? AppTheme.warningAmberLight : AppTheme.errorRedLight,
          foregroundColor:
              isWarning ? AppTheme.warningAmber : AppTheme.errorRed,
          title: _titleForError(error!.type),
          message: error!.message,
          actionLabel: onRetry != null ? 'Coba Lagi' : null,
          onAction: onRetry,
        ),
      );
    }

    if (deviceRestarted) {
      banners.add(
        _BannerCard(
          icon: Icons.restart_alt_rounded,
          backgroundColor: AppTheme.warningAmberLight,
          foregroundColor: AppTheme.warningAmber,
          title: 'ESP32 Baru Saja Restart',
          message:
              'Uptime perangkat kembali dari awal. Koneksi telah dipulihkan otomatis.',
          actionLabel: onDismissRestart != null ? 'Tutup' : null,
          onAction: onDismissRestart,
        ),
      );
    }

    if (isStale && error == null) {
      banners.add(
        const _BannerCard(
          icon: Icons.schedule_rounded,
          backgroundColor: AppTheme.warningAmberLight,
          foregroundColor: AppTheme.warningAmber,
          title: 'Data Tidak Real-Time (Stale)',
          message:
              'Pembaruan data terhenti sementara. Angka yang ditampilkan adalah pembacaan terakhir.',
        ),
      );
    }

    if (banners.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        for (var i = 0; i < banners.length; i++) ...[
          banners[i],
          if (i < banners.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  String _titleForError(Esp32ErrorType type) {
    return switch (type) {
      Esp32ErrorType.deviceNotFound => 'ESP32 Tidak Ditemukan',
      Esp32ErrorType.notConnectedToEspWifi => 'Belum Terhubung ke Wi-Fi ESP32',
      Esp32ErrorType.timeout => 'Koneksi Timeout',
      Esp32ErrorType.pzemSensorDisconnected => 'Sensor PZEM Tidak Terdeteksi',
      Esp32ErrorType.webSocketDisconnected => 'WebSocket Terputus',
      Esp32ErrorType.deviceRestarted => 'ESP32 Restart',
      Esp32ErrorType.lampControlFailed => 'Kontrol Lampu Gagal',
      Esp32ErrorType.invalidSensorData => 'Data Sensor Tidak Valid',
      Esp32ErrorType.unknown => 'Gangguan Koneksi',
    };
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: foregroundColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foregroundColor, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: foregroundColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
