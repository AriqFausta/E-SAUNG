import 'package:material_ui/material_ui.dart';

import '../services/connection_service.dart';
import '../theme/app_theme.dart';

/// Compact pill badge showing the current ESP32 connection status.
class ConnectionBadge extends StatelessWidget {
  const ConnectionBadge({
    super.key,
    required this.state,
    this.isMockMode = false,
  });

  final Esp32ConnectionState state;
  final bool isMockMode;

  @override
  Widget build(BuildContext context) {
    final (label, bgColor, fgColor, icon) = switch (state) {
      Esp32ConnectionState.connected => (
          isMockMode ? 'Connected (Demo)' : 'Connected',
          AppTheme.greenAccentLight,
          AppTheme.greenAccent,
          Icons.wifi_rounded,
        ),
      Esp32ConnectionState.connecting => (
          'Connecting...',
          AppTheme.warningAmberLight,
          AppTheme.warningAmber,
          Icons.sync_rounded,
        ),
      Esp32ConnectionState.reconnecting => (
          'Reconnecting...',
          AppTheme.warningAmberLight,
          AppTheme.warningAmber,
          Icons.autorenew_rounded,
        ),
      Esp32ConnectionState.disconnected => (
          'Disconnected',
          AppTheme.errorRedLight,
          AppTheme.errorRed,
          Icons.wifi_off_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fgColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: fgColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
