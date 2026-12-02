import 'package:flutter/material.dart';

import '../session/mock_session.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'listening_device.dart';

/// Asks where the listener will play the exercises. Returns the choice
/// (null if the dialog closed without one).
Future<ListeningDevice?> chooseListeningDevice(
  BuildContext context, {
  bool dismissible = true,
}) async {
  final device = await showDialog<ListeningDevice>(
    context: context,
    barrierDismissible: dismissible,
    builder: (context) => const _ListeningDialog(),
  );
  if (device != null) await MockSession.setListeningDevice(device.name);
  return device;
}

/// The first time a practice opens, asks where the listener will play it.
Future<void> ensureListeningDevice(BuildContext context) async {
  if (ListeningDevice.current != null) return;
  await chooseListeningDevice(context, dismissible: false);
}

class _ListeningDialog extends StatelessWidget {
  const _ListeningDialog();

  @override
  Widget build(BuildContext context) {
    final current = ListeningDevice.current;
    final first = current == null;
    return AlertDialog(
      backgroundColor: const Color(0xFF12151C),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (first) ...[
            Text(
              'ANTES DE EMPEZAR',
              style: AppTypography.caption.copyWith(
                color: AppColors.cyan,
                fontSize: 11,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text('¿Dónde vas a escuchar?', style: AppTypography.cardTitle),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            first
                ? 'Es importante: cada parlante deja oír cosas distintas. Así te damos ejercicios que de verdad puedas escuchar. Puedes cambiarlo cuando quieras.'
                : 'Así te damos ejercicios que puedas oír bien.',
            style: AppTypography.caption.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          for (final device in ListeningDevice.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(device.icon, color: AppColors.cyan),
              title: Text(
                device.label,
                style: AppTypography.caption.copyWith(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                ),
              ),
              subtitle: Text(
                switch (device) {
                  ListeningDevice.phone =>
                    'Los graves muy profundos no se oyen: esos ejercicios no saldrán.',
                  ListeningDevice.headphones =>
                    'Mejor de diadema. Todos los ejercicios.',
                  ListeningDevice.monitors =>
                    'La mejor escucha. Todos los ejercicios.',
                },
                style: AppTypography.caption.copyWith(fontSize: 12),
              ),
              trailing: device == current
                  ? const Icon(Icons.check_rounded, color: AppColors.cyan)
                  : null,
              onTap: () => Navigator.pop(context, device),
            ),
        ],
      ),
    );
  }
}

/// "Escuchando en: …" under a section title, to change the device. On a
/// phone it invites to use headphones or the computer, without numbers.
class ListeningDeviceChip extends StatefulWidget {
  const ListeningDeviceChip({super.key});

  @override
  State<ListeningDeviceChip> createState() => _ListeningDeviceChipState();
}

class _ListeningDeviceChipState extends State<ListeningDeviceChip> {
  Future<void> _change() async {
    await chooseListeningDevice(context);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final device = ListeningDevice.current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: _change,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  device?.icon ?? Icons.hearing_rounded,
                  size: 15,
                  color: AppColors.cyan,
                ),
                const SizedBox(width: 6),
                Text(
                  device == null
                      ? '¿Dónde vas a escuchar?'
                      : 'Escuchando en: ${device.short}',
                  style: AppTypography.caption.copyWith(
                    fontSize: 12,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Cambiar',
                  style: AppTypography.caption.copyWith(
                    fontSize: 12,
                    color: AppColors.cyan,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (device == ListeningDevice.phone) ...[
          const SizedBox(height: 6),
          Text(
            'Con audífonos o monitores se abren más ejercicios. También puedes abrir Ear Trainer en tu computador.',
            style: AppTypography.caption.copyWith(
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}
