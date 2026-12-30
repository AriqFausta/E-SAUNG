import 'package:material_ui/material_ui.dart';

import '../models/lamp_status.dart';
import '../theme/app_theme.dart';

/// Interactive power control widget for the ESP32 relay lamp.
///
/// Shows a loading indicator while a command is in-flight and disables
/// repeated taps until the ESP32 responds.
class LampSwitch extends StatelessWidget {
  const LampSwitch({
    super.key,
    required this.lampStatus,
    required this.isConnected,
    required this.isSendingCommand,
    required this.onTogglePressed,
  });

  final LampStatus? lampStatus;
  final bool isConnected;
  final bool isSendingCommand;
  final VoidCallback onTogglePressed;

  @override
  Widget build(BuildContext context) {
    final isOn = lampStatus?.isOn ?? false;
    final canInteract = isConnected && !isSendingCommand && lampStatus != null;

    final statusColor = !isConnected
        ? AppTheme.textSecondary
        : (isOn ? AppTheme.greenAccent : AppTheme.navyPrimary);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOn && isConnected
                    ? AppTheme.greenAccentLight
                    : AppTheme.surfaceBackground,
                border: Border.all(
                  color: statusColor.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: isSendingCommand
                  ? const Center(
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      ),
                    )
                  : Icon(
                      isOn
                          ? Icons.lightbulb_rounded
                          : Icons.lightbulb_outline_rounded,
                      size: 48,
                      color: statusColor,
                    ),
            ),
            const SizedBox(height: 16),
            Text(
              lampStatus?.lampName ?? 'Lampu Utama',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: isOn
                    ? AppTheme.greenAccentLight
                    : AppTheme.surfaceBackground,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                isSendingCommand
                    ? 'Mengirim perintah...'
                    : 'Status: ${lampStatus?.state ?? '-'}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isOn ? AppTheme.greenAccent : AppTheme.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canInteract ? onTogglePressed : null,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      isOn ? AppTheme.navyPrimary : AppTheme.greenAccent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: Icon(
                  isOn ? Icons.power_settings_new_rounded : Icons.power_rounded,
                ),
                label: Text(
                  isSendingCommand
                      ? 'Menunggu Konfirmasi ESP32...'
                      : (isOn ? 'Matikan Lampu' : 'Nyalakan Lampu'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
