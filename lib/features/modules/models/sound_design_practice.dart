import 'dart:math';

import '../../../core/session/mock_session.dart';
import '../../exercises/data/exercise_repository.dart';
import '../../exercises/models/exercise.dart';
import 'practice_levels.dart';

/// Diseño sonoro practices (Premium). Exercises come from
/// tools/generate_sound_design.dart; tags.drill says which practice.
enum SoundDesignDrill { ambience, take, distance, mix, compression, continuity }

abstract final class SoundDesignPractice {
  static const module = 'disenoSonoro';

  static String title(SoundDesignDrill drill) => switch (drill) {
    SoundDesignDrill.ambience => '¿Qué ambiente es?',
    SoundDesignDrill.take => '¿Qué le pasa a esta toma?',
    SoundDesignDrill.distance => '¿Cerca o lejos?',
    SoundDesignDrill.mix => '¿Qué ajustarías en esta mezcla?',
    SoundDesignDrill.compression => '¿Natural o comprimida?',
    SoundDesignDrill.continuity => '¿Se nota el corte?',
  };

  static String detail(SoundDesignDrill drill) => switch (drill) {
    SoundDesignDrill.ambience =>
      'Escucha un lugar y reconócelo entre otros que suenan parecido.',
    SoundDesignDrill.take =>
      'Una toma de diálogo con un problema sutil, o limpia. Escúchala como sonidista.',
    SoundDesignDrill.distance =>
      'Una voz o un reloj grabados a distintas distancias del micrófono, con el volumen igualado.',
    SoundDesignDrill.mix =>
      'Diálogo con música de cine: ¿bajarías la música, la subirías o está bien?',
    SoundDesignDrill.compression =>
      'Voz, piano, guitarra o un reloj, tal como se grabaron o aplastados por un compresor.',
    SoundDesignDrill.continuity =>
      'Una frase partida en dos tomas: ¿el fondo y el micrófono siguen iguales en el corte?',
  };

  /// Whether [drill] has a guided listening reference.
  static bool hasReference(SoundDesignDrill drill) =>
      drill == SoundDesignDrill.compression;

  /// Shown on top of the reference screen.
  static String referenceIntro(SoundDesignDrill drill) => switch (drill) {
    SoundDesignDrill.compression =>
      'Escucha cómo suena un mismo sonido natural, comprimido con moderación y sobrecomprimido, siempre con el mismo volumen. Así aprendes a reconocer cuándo se pasó la mano.',
    _ => '',
  };

  /// Levels of [drill], if it has them.
  static LevelLadder? ladder(SoundDesignDrill drill) =>
      drill == SoundDesignDrill.distance ? LevelLadder.soundDistance : null;

  /// What [level] of [drill] asks.
  static String? levelDetail(SoundDesignDrill drill, int level) =>
      switch (drill) {
        SoundDesignDrill.distance =>
          level == 1
              ? 'Cerca o lejos: pocos centímetros contra un metro.'
              : 'Tres distancias: cerca, a 30 cm y a un metro.',
        _ => null,
      };

  /// Exercises of [drill] the listener can open; with [level], only that
  /// level.
  static List<Exercise> of(SoundDesignDrill drill, {int? level}) {
    return [
      for (final exercise in ExerciseRepository.instance.byModule(module))
        if (exercise.tags['drill'] == drill.name &&
            (level == null || exercise.tags['level'] == '$level') &&
            ExerciseRepository.instance.isPlayable(exercise) &&
            MockSession.allowsAccess(exercise.access))
          exercise,
    ];
  }

  /// Next exercise; none repeats until the rest have come out.
  static Exercise? pick(
    SoundDesignDrill drill, {
    int? level,
    String? avoidId,
    Random? random,
  }) {
    return NoRepeatPicker.pick(
      'sound_design_${drill.name}_${level ?? 0}',
      of(drill, level: level),
      avoidId: avoidId,
      random: random,
    );
  }
}
