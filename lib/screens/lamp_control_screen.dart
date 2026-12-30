import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/lamp_status.dart';
import '../providers/device_provider.dart';
import '../providers/lamp_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/stale_data_banner.dart';

/// Page 3: Smart Saung Lamp Control screen supporting Saung & Pendopo relays,
/// AUTO/MANUAL mode, schedule configuration, and RTC time sync.
class LampControlScreen extends StatelessWidget {
  const LampControlScreen({super.key});

  Future<void> _handleToggle(
    BuildContext context,
    LampProvider lampProvider,
    LampStatus zone,
  ) async {
    if (lampProvider.isSendingCommand) return;

    if (zone.isOn) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Konfirmasi Matikan Lampu'),
          content: Text(
            'Apakah Anda yakin ingin mematikan ${zone.lampName}? Mode akan otomatis berpindah ke MANUAL.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.navyPrimary,
              ),
              child: const Text('Matikan'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    final targetState = zone.isOn ? 'OFF' : 'ON';
    final success = await lampProvider.setLampState(
      targetState,
      lampKey: zone.key,
    );
    if (!context.mounted) return;
    _showResultSnackBar(context, success, lampProvider.lastActionMessage);
  }

  Future<void> _handleModeChange(
    BuildContext context,
    LampProvider lampProvider,
    LampStatus zone,
    String mode,
  ) async {
    if (lampProvider.isSendingCommand) return;
    final success = await lampProvider.setLampMode(mode, lampKey: zone.key);
    if (!context.mounted) return;
    _showResultSnackBar(context, success, lampProvider.lastActionMessage);
  }

  Future<void> _handleEditSchedule(
    BuildContext context,
    LampProvider lampProvider,
    LampStatus zone,
  ) async {
    if (lampProvider.isSendingCommand) return;

    final initialOn = _parseTimeOfDay(zone.scheduleOn);
    final initialOff = _parseTimeOfDay(zone.scheduleOff);

    final pickedOn = await showTimePicker(
      context: context,
      initialTime: initialOn,
      helpText: 'Jam Nyala Otomatis (${zone.lampName})',
    );
    if (pickedOn == null || !context.mounted) return;

    final pickedOff = await showTimePicker(
      context: context,
      initialTime: initialOff,
      helpText: 'Jam Mati Otomatis (${zone.lampName})',
    );
    if (pickedOff == null || !context.mounted) return;

    final onStr = _formatTimeOfDay(pickedOn);
    final offStr = _formatTimeOfDay(pickedOff);

    if (onStr == offStr) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam nyala dan jam mati tidak boleh sama.'),
          backgroundColor: AppTheme.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final success = await lampProvider.setLampSchedule(
      lampKey: zone.key,
      scheduleOn: onStr,
      scheduleOff: offStr,
    );
    if (!context.mounted) return;
    _showResultSnackBar(context, success, lampProvider.lastActionMessage);
  }

  Future<void> _handleSyncRtc(
    BuildContext context,
    LampProvider lampProvider,
  ) async {
    if (lampProvider.isSendingCommand) return;
    final success = await lampProvider.syncRtcTime();
    if (!context.mounted) return;
    _showResultSnackBar(context, success, lampProvider.lastActionMessage);
  }

  void _showResultSnackBar(
    BuildContext context,
    bool success,
    String? message,
  ) {
    if (success && message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppTheme.greenAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  TimeOfDay _parseTimeOfDay(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
        return TimeOfDay(hour: h, minute: m);
      }
    }
    return const TimeOfDay(hour: 18, minute: 0);
  }

  String _formatTimeOfDay(TimeOfDay t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final device = context.watch<DeviceProvider>();
    final lamp = context.watch<LampProvider>();

    return RefreshIndicator(
      onRefresh: lamp.fetchLampStatus,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StatusAlertBanner(
            error: device.error ?? lamp.error,
            onRetry: device.isConnected
                ? lamp.fetchLampStatus
                : device.reconnect,
          ),
          if (device.error != null || lamp.error != null)
            const SizedBox(height: 14),

          // RTC DS1307 Time Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.navyPrimary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.schedule_rounded,
                      color: AppTheme.navyPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Waktu RTC ESP32 (DS1307)',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          lamp.rtcTime ?? '--:--',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: device.isConnected && !lamp.isSendingCommand
                        ? () => _handleSyncRtc(context, lamp)
                        : null,
                    icon: lamp.activeCommandKey == 'rtc'
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Sinkron Jam'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (lamp.lamps.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Menunggu data status lampu dari ESP32...',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              ),
            )
          else
            for (var i = 0; i < lamp.lamps.length; i++) ...[
              _LampZoneCard(
                zone: lamp.lamps[i],
                isConnected: device.isConnected,
                isBusy: lamp.isSendingCommand,
                isThisZoneBusy: lamp.activeCommandKey == lamp.lamps[i].key,
                onToggle: () => _handleToggle(context, lamp, lamp.lamps[i]),
                onModeChanged: (mode) =>
                    _handleModeChange(context, lamp, lamp.lamps[i], mode),
                onEditSchedule: () =>
                    _handleEditSchedule(context, lamp, lamp.lamps[i]),
              ),
              if (i < lamp.lamps.length - 1) const SizedBox(height: 14),
            ],
          const SizedBox(height: 12),
          const Text(
            'Catatan: Menyalakan/mematikan manual memindahkan zona ke mode MANUAL. Pilih AUTO agar mengikuti jadwal RTC.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LampZoneCard extends StatelessWidget {
  const _LampZoneCard({
    required this.zone,
    required this.isConnected,
    required this.isBusy,
    required this.isThisZoneBusy,
    required this.onToggle,
    required this.onModeChanged,
    required this.onEditSchedule,
  });

  final LampStatus zone;
  final bool isConnected;
  final bool isBusy;
  final bool isThisZoneBusy;
  final VoidCallback onToggle;
  final ValueChanged<String> onModeChanged;
  final VoidCallback onEditSchedule;

  @override
  Widget build(BuildContext context) {
    final canInteract = isConnected && !isBusy;
    final statusColor = !isConnected
        ? AppTheme.textSecondary
        : (zone.isOn ? AppTheme.greenAccent : AppTheme.navyPrimary);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: zone.isOn && isConnected
                        ? AppTheme.greenAccentLight
                        : AppTheme.surfaceBackground,
                  ),
                  child: isThisZoneBusy
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        )
                      : Icon(
                          zone.isOn
                              ? Icons.lightbulb_rounded
                              : Icons.lightbulb_outline_rounded,
                          color: statusColor,
                          size: 28,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        zone.lampName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Relay: ${zone.relayStatus ? 'Aktif (ON)' : 'Nonaktif (OFF)'} • Mode ${zone.controlMode.toUpperCase()}',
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
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: zone.isOn
                        ? AppTheme.greenAccentLight
                        : AppTheme.surfaceBackground,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    zone.state,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: zone.isOn
                          ? AppTheme.greenAccent
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Mode selector: AUTO vs MANUAL
            Row(
              children: [
                const Text(
                  'Mode Operasi:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const Spacer(),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'AUTO', label: Text('AUTO')),
                    ButtonSegment(value: 'MANUAL', label: Text('MANUAL')),
                  ],
                  selected: {zone.isAuto ? 'AUTO' : 'MANUAL'},
                  onSelectionChanged: canInteract
                      ? (selected) => onModeChanged(selected.first)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Schedule row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 16,
                    color: AppTheme.navyPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jadwal: ${zone.scheduleOn} – ${zone.scheduleOff}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: canInteract ? onEditSchedule : null,
                    child: const Text('Ubah Jadwal'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Power Button
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canInteract ? onToggle : null,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      zone.isOn ? AppTheme.navyPrimary : AppTheme.greenAccent,
                ),
                icon: Icon(
                  zone.isOn
                      ? Icons.power_settings_new_rounded
                      : Icons.power_rounded,
                ),
                label: Text(
                  isThisZoneBusy
                      ? 'Menunggu Konfirmasi ESP32...'
                      : (zone.isOn
                          ? 'Matikan ${zone.lampName}'
                          : 'Nyalakan ${zone.lampName}'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
