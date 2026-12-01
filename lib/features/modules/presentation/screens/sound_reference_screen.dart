import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/audio/exercise_audio_player.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../models/sound_design_practice.dart';
import '../widgets/module_screen_layout.dart';

/// Guided listening reference for a Diseño sonoro practice
/// (tools/generate_sound_design.dart writes the track and its cues to
/// [SoundReference.path]). Nothing plays until the listener presses play;
/// while it plays, the example that sounds lights up with what to notice.
class SoundReferenceScreen extends StatefulWidget {
  const SoundReferenceScreen({super.key, required this.drill});

  final SoundDesignDrill drill;

  @override
  State<SoundReferenceScreen> createState() => _SoundReferenceScreenState();
}

class SoundReferenceCue {
  const SoundReferenceCue(this.start, this.end, this.label, this.detail);

  final double start, end;
  final String label, detail;
}

class SoundReference {
  const SoundReference(this.drill, this.audio, this.seconds, this.cues);

  static const path = 'assets/data/sound_design_reference.json';

  final String drill;
  final String audio;
  final double seconds;
  final List<SoundReferenceCue> cues;

  static List<SoundReference> parse(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    return [
      for (final t in (data['tracks'] as List).cast<Map<String, dynamic>>())
        SoundReference(
          t['drill'] as String,
          t['audio'] as String,
          (t['seconds'] as num).toDouble(),
          [
            for (final c in (t['cues'] as List).cast<Map<String, dynamic>>())
              SoundReferenceCue(
                (c['start'] as num).toDouble(),
                (c['end'] as num).toDouble(),
                c['label'] as String,
                c['detail'] as String,
              ),
          ],
        ),
    ];
  }

  /// Cue sounding (or just sounded) at [seconds]; null before the first.
  SoundReferenceCue? at(double seconds) {
    SoundReferenceCue? current;
    for (final cue in cues) {
      if (cue.start <= seconds + 0.05) current = cue;
    }
    return current;
  }
}

class _SoundReferenceScreenState extends State<SoundReferenceScreen> {
  final ExerciseAudioPlayer _player = ExerciseAudioPlayer();
  static const _slot = 'guide';

  SoundReference? _reference;

  @override
  void initState() {
    super.initState();
    _player.onPlaybackStateChanged = () {
      if (mounted) setState(() {});
    };
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final all = SoundReference.parse(
        await rootBundle.loadString(SoundReference.path),
      );
      final mine = all.where((r) => r.drill == widget.drill.name);
      if (mounted && mine.isNotEmpty) setState(() => _reference = mine.first);
    } catch (error) {
      debugPrint('SoundReference: no se pudo leer la referencia ($error)');
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle(SoundReference reference) async {
    try {
      await _player.playOption(_slot, reference.audio);
    } catch (error) {
      debugPrint('SoundReference: audio inexistente (${reference.audio})');
    }
  }

  String _time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final caption = AppTypography.caption.copyWith(
      fontSize: 12,
      height: 1.4,
      color: AppColors.textSecondary,
    );
    final reference = _reference;
    final snap = _player.snapshot;
    final active = snap.isActive(_slot);
    final playing = snap.isPlayingOption(_slot);
    final seconds = active ? snap.position.inMilliseconds / 1000 : -1.0;
    final current = active ? reference?.at(seconds) : null;

    return ModuleScreenLayout(
      title: 'Referencia: ${SoundDesignPractice.title(widget.drill)}',
      subtitle: SoundDesignPractice.referenceIntro(widget.drill),
      children: [
        _Card(
          title: 'Escucha la referencia',
          children: [
            Text(
              'Cada sonido aparece tres veces con el mismo volumen. Nada suena '
              'hasta que le des play; puedes pausar cuando quieras.',
              style: caption,
            ),
            const SizedBox(height: 12),
            if (reference != null) ...[
              SizedBox(
                width: double.infinity,
                child: GradientButton(
                  label: playing
                      ? 'PAUSAR'
                      : snap.isPausedOption(_slot)
                      ? 'CONTINUAR'
                      : 'ESCUCHAR',
                  icon: playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  emphasized: true,
                  onPressed: () => unawaited(_toggle(reference)),
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: active ? snap.progress : 0,
                  minHeight: 3,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  color: AppColors.cyan,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                active
                    ? '${_time(snap.position)} / ${_time(snap.duration)}'
                    : '${reference.cues.length} ejemplos · '
                          '${(reference.seconds / 60).ceil()} min',
                style: caption,
              ),
            ],
          ],
        ),
        _Card(
          title: 'Ahora suena',
          children: [
            Text(
              current?.label ?? '—',
              style: AppTypography.display(24).copyWith(
                color: current == null
                    ? AppColors.textSecondary
                    : AppColors.cyan,
              ),
            ),
            const SizedBox(height: 6),
            Text(current?.detail ?? 'Dale play para empezar.', style: caption),
          ],
        ),
        if (reference != null)
          _Card(
            title: 'Qué escuchar',
            children: [
              for (final cue in reference.cues)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: identical(cue, current)
                        ? AppColors.cyan.withValues(alpha: 0.12)
                        : null,
                    border: Border.all(
                      color: identical(cue, current)
                          ? AppColors.cyan
                          : AppColors.textSecondary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    cue.label,
                    style: AppTypography.cardTitle.copyWith(
                      fontSize: 14,
                      color: identical(cue, current) ? AppColors.cyan : null,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      accent: AppColors.cyan,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.cardTitle.copyWith(fontSize: 16, height: 1.25),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}
