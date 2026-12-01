import 'package:flutter/material.dart';

import '../../../../core/auth/account_prompt.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_motion.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../models/sound_design_practice.dart';
import '../widgets/level_selector.dart';
import '../widgets/module_screen_layout.dart';
import 'eq_band_exercise_screen.dart';
import 'sound_reference_screen.dart';

/// Diseño sonoro (Premium): one card per practice; the ones with levels
/// show the level selector.
class SoundDesignScreen extends StatefulWidget {
  const SoundDesignScreen({super.key});

  static const accent = Color(0xFFFB923C);

  @override
  State<SoundDesignScreen> createState() => _SoundDesignScreenState();
}

class _SoundDesignScreenState extends State<SoundDesignScreen> {
  /// Level chosen per practice; starts at the highest unlocked.
  final Map<SoundDesignDrill, int> _levels = {
    for (final drill in SoundDesignDrill.values)
      if (SoundDesignPractice.ladder(drill) case final ladder?)
        drill: ladder.playable,
  };

  Future<void> _open(SoundDesignDrill drill) async {
    if (!await ensureCanPractice(context) || !mounted) return;
    final level = _levels[drill];
    final exercise = SoundDesignPractice.pick(drill, level: level);
    if (exercise == null) return;
    final ladder = SoundDesignPractice.ladder(drill);
    final before = ladder?.playable;
    await Navigator.push(
      context,
      AppTransitions.cinematicRoute<void>(
        settings: const RouteSettings(name: '/module/diseno-sonoro/practica'),
        screen: EqBandExerciseScreen.soundDesign(
          drill: drill,
          exercise: exercise,
          level: level,
        ),
      ),
    );
    if (!mounted) return;
    // A level unlocked during the practice becomes the selected one.
    setState(() {
      if (ladder != null && ladder.playable != before) {
        _levels[drill] = ladder.playable;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ModuleScreenLayout(
      title: 'Diseño sonoro',
      subtitle: 'Sonido para cine, video y podcast.',
      children: [
        for (final drill in SoundDesignDrill.values)
          if (SoundDesignPractice.of(drill).isNotEmpty)
            GlassPanel(
              accent: SoundDesignScreen.accent,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    SoundDesignPractice.title(drill),
                    style: AppTypography.cardTitle.copyWith(
                      fontSize: 16,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    SoundDesignPractice.detail(drill),
                    style: AppTypography.caption.copyWith(
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  if (SoundDesignPractice.ladder(drill) case final ladder?) ...[
                    const SizedBox(height: 10),
                    LevelSelector(
                      ladder: ladder,
                      selected: _levels[drill]!,
                      detail: SoundDesignPractice.levelDetail(
                        drill,
                        _levels[drill]!,
                      ),
                      onSelect: (level) =>
                          setState(() => _levels[drill] = level),
                    ),
                  ],
                  const SizedBox(height: 10),
                  GradientButton(
                    label: 'PRACTICAR',
                    compact: true,
                    dense: true,
                    icon: Icons.play_arrow_rounded,
                    emphasized: true,
                    onPressed: () => _open(drill),
                  ),
                  if (SoundDesignPractice.hasReference(drill))
                    TextButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        AppTransitions.cinematicRoute<void>(
                          settings: const RouteSettings(
                            name: '/module/diseno-sonoro/referencia',
                          ),
                          screen: SoundReferenceScreen(drill: drill),
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.cyan,
                      ),
                      icon: const Icon(Icons.headphones_rounded, size: 18),
                      label: const Text('Escuchar la referencia'),
                    ),
                ],
              ),
            ),
        if (SoundDesignDrill.values.every(
          (drill) => SoundDesignPractice.of(drill).isEmpty,
        ))
          Text(
            'Los ejercicios de Diseño sonoro son parte de Premium.',
            style: AppTypography.caption.copyWith(color: AppColors.amber),
          ),
      ],
    );
  }
}
