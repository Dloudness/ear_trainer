import 'dart:math';

import '../../../core/session/mock_session.dart';
import '../../exercises/data/exercise_repository.dart';
import '../../exercises/models/exercise.dart';
import 'practice_levels.dart';

/// Diseño sonoro practices, in the order they are shown. Which opens which
/// is in `Practice`; what is free is in the catalog (access). Exercises come
/// from tools/generate_sound_design.dart and, for [take],
/// tools/generate_sound_take.dart; tags.drill says which practice.
enum SoundDesignDrill { ambience, compression, continuity, distance, take }

abstract final class SoundDesignPractice {
  static const module = 'disenoSonoro';

  static String title(SoundDesignDrill drill) => switch (drill) {
    SoundDesignDrill.ambience => '¿Qué ambiente es?',
    SoundDesignDrill.take => '¿Qué ajustarías en esta toma?',
    SoundDesignDrill.distance => '¿Cerca o lejos?',
    SoundDesignDrill.compression => '¿Natural o comprimida?',
    SoundDesignDrill.continuity => '¿Se nota el corte?',
  };

  static String detail(SoundDesignDrill drill) => switch (drill) {
    SoundDesignDrill.ambience =>
      'Escucha un lugar y reconócelo entre otros que suenan parecido.',
    SoundDesignDrill.take =>
      'Una voz sola, con música o en un lugar. Decide qué arreglar: lo que más se oye no siempre es el problema.',
    SoundDesignDrill.distance =>
      'Una voz o un reloj grabados a distintas distancias del micrófono, con el volumen igualado.',
    SoundDesignDrill.compression =>
      'Voz, piano, guitarra o un reloj, tal como se grabaron o aplastados por un compresor.',
    SoundDesignDrill.continuity =>
      'Una frase partida en dos tomas: ¿el fondo, el micrófono y la sala siguen iguales en el corte?',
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
  static LevelLadder? ladder(SoundDesignDrill drill) => switch (drill) {
    SoundDesignDrill.distance => LevelLadder.soundDistance,
    SoundDesignDrill.take => LevelLadder.soundTake,
    _ => null,
  };

  /// What [level] of [drill] asks.
  static String? levelDetail(
    SoundDesignDrill drill,
    int level,
  ) => switch (drill) {
    SoundDesignDrill.distance =>
      level == 1
          ? 'Cerca o lejos: pocos centímetros contra un metro.'
          : 'Tres distancias: cerca, a 30 cm y a un metro.',
    SoundDesignDrill.take => switch (level) {
      1 =>
        'Problemas evidentes, que se oyen incluso en el altavoz del celular.',
      2 => 'Problemas moderados, como en un rodaje real. Mejor con audífonos.',
      _ =>
        'Problemas sutiles, y los zumbidos se reconocen por su frecuencia. Con audífonos.',
    },
    _ => null,
  };

  /// Exercises of [drill] the listener can open; with [level], only that
  /// level.
  static List<Exercise> of(SoundDesignDrill drill, {int? level}) {
    return [
      for (final exercise in all(drill))
        if ((level == null || exercise.tags['level'] == '$level') &&
            MockSession.allowsAccess(exercise.access) &&
            !(isSample(drill) && _answered(exercise)))
          exercise,
    ];
  }

  /// Without Premium, [take] is only a pair of exercises to try: each comes
  /// once, and after them the plans.
  static bool isSample(SoundDesignDrill drill) =>
      drill == SoundDesignDrill.take && !MockSession.hasPremium;

  static bool _answered(Exercise exercise) =>
      MockSession.completedExercises.any((item) => item.id == exercise.id);

  /// Every playable exercise of [drill], whatever its access.
  static List<Exercise> all(SoundDesignDrill drill) => [
    for (final exercise in ExerciseRepository.instance.byModule(module))
      if (exercise.tags['drill'] == drill.name &&
          ExerciseRepository.instance.isPlayable(exercise))
        exercise,
  ];

  /// Nothing of [drill] can be opened without Premium.
  static bool isLocked(SoundDesignDrill drill) =>
      all(drill).isNotEmpty && of(drill).isEmpty;

  /// Some of [drill] is open and more comes with Premium.
  static bool hasMoreInPremium(SoundDesignDrill drill) =>
      !MockSession.hasPremium &&
      of(drill).isNotEmpty &&
      all(drill).any((exercise) => exercise.access == 'premium');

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
