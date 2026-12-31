import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/cinematic_screen.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/widgets/premium_back_button.dart';

/// Recordings by others whose license asks for credit. The text comes from
/// audio_masters/recordings/voz_en_vctk.txt: do not drop the author, the
/// license or the note about the changes (CC BY 4.0 requires them).
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final body = AppTypography.caption.copyWith(fontSize: 14, height: 1.55);
    return CinematicScreen(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: PremiumBackButton(label: 'Volver'),
              ),
              const SizedBox(height: 22),
              Text(
                'Créditos',
                style: AppTypography.display(
                  26,
                ).copyWith(letterSpacing: 0.5, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 18),
              GlassPanel(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Voces en inglés',
                      style: AppTypography.cardTitle,
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      'CSTR VCTK Corpus 0.92, de Junichi Yamagishi, Christophe '
                      'Veaux y Kirsten MacDonald. The Centre for Speech '
                      'Technology Research, University of Edinburgh.\n'
                      'doi.org/10.7488/ds/2645',
                      style: body,
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      'Licencia Creative Commons Atribución 4.0 Internacional '
                      '(CC BY 4.0):\ncreativecommons.org/licenses/by/4.0',
                      style: body,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Las grabaciones se modificaron: se unieron frases y se '
                      'procesaron para los ejercicios (ecualización, compresión '
                      'y nivel).',
                      style: body.copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
