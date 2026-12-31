import 'dart:math';

import '../../../core/session/mock_session.dart';
import '../../exercises/data/exercise_repository.dart';
import '../../exercises/models/exercise.dart';
import '../../onboarding/models/onboarding_option.dart';
import 'practice_levels.dart';

enum EqSource { music, pink, filter, shelf, resonance, problem }

/// Random practice for one advanced EQ source.
///
/// Each exercise is one frequency and one gain. The next draw skips the
/// adjustment just heard when another one is available.
abstract final class EqPractice {
  static const musicTitle = 'Música';
  static const pinkTitle = 'Ruido rosa';

  static const filterTitle = 'Filtros';

  static String title(EqSource source) {
    return switch (source) {
      EqSource.music => musicTitle,
      EqSource.pink => pinkTitle,
      EqSource.filter => filterTitle,
      EqSource.shelf => 'Shelves',
      EqSource.resonance => 'Resonancias',
      EqSource.problem => 'Problemas de voz y guitarra',
    };
  }

  static String detail(EqSource source) {
    return switch (source) {
      EqSource.music =>
        'Fragmento con una sola banda identificable en el ejemplo.',
      EqSource.pink =>
        'Ruido rosa con una banda realzada o recortada. Compáralo con el ruido rosa limpio.',
      EqSource.filter =>
        'Pasa altos y pasa bajos sobre música real, con pendientes de 6 a 24 dB por octava.',
      EqSource.shelf =>
        'Graves y agudos subidos o bajados como un escalón, sobre música real.',
      EqSource.resonance =>
        'Una nota que zumba o silba por encima del resto, en voz y guitarra.',
      EqSource.problem =>
        'Voz embarrada, nasal o sibilante; guitarra retumbante o chillona. Ponle nombre al problema.',
    };
  }

  /// Levels of each source, when it has them.
  static LevelLadder? ladder(EqSource source) => switch (source) {
    EqSource.pink => LevelLadder.pink,
    EqSource.filter => LevelLadder.filters,
    EqSource.shelf => LevelLadder.shelves,
    EqSource.resonance => LevelLadder.resonances,
    EqSource.problem => LevelLadder.problems,
    EqSource.music => null,
  };

  /// What [level] asks, for the level selector and the exercise screen.
  static String levelDetail(EqSource source, int level) {
    if (source == EqSource.pink) return pinkLevelDetail(level);
    final details = switch (source) {
      EqSource.shelf => const [
        '¿Qué cambió? Más o menos graves, más o menos agudos.',
        '¿Cuánto? ±3, ±6 o ±9 dB.',
        '¿En qué frecuencia está el shelf?',
      ],
      EqSource.resonance => const [
        '¿Resonancia en graves, en medios o en agudos?',
        '¿Resonancia o corte? ¿Y en qué frecuencia?',
        'Resonancias sutiles: +6, +3 y +2 dB.',
      ],
      EqSource.problem => const [
        '¿Cuál de los dos problemas tiene?',
        '¿Cuál de los cuatro problemas tiene?',
        '¿En qué frecuencia está el exceso?',
      ],
      _ => const [
        '¿Corte de graves o corte de agudos?',
        '¿Corte o resonancia? ¿Y en qué frecuencia?',
        'La pendiente (6 a 24 dB/oct) y el corte por tercios de octava.',
      ],
    };
    return details[(level - 1).clamp(0, 2)];
  }

  /// Listens to the clean pink noise allowed at each level (0 hides it).
  static int pinkReferenceListens(int level) {
    return switch (level) {
      1 => 2,
      2 => 1,
      _ => 0,
    };
  }

  static String pinkLevelDetail(int level) {
    return switch (pinkReferenceListens(level)) {
      2 =>
        'El ejemplo pasa de limpio a ecualizado y vuelve. Ruido limpio aparte: 2 escuchas.',
      1 =>
        'El ejemplo pasa de limpio a ecualizado y vuelve. Ruido limpio aparte: 1 escucha.',
      _ => 'Sin referencia: solo el ruido ya ecualizado, sin transición.',
    };
  }

  /// Levels 1 and 2 play the example that moves clean → EQ → clean.
  static bool pinkUsesSweep(int level) => pinkReferenceListens(level) > 0;

  /// Exercises of [source]. With [level], only that level (every source but
  /// pink noise, whose level changes how it is heard, not which exercises).
  static List<Exercise> of(EqSource source, {int? level}) {
    final module = OnboardingOption.ecualizacionFrecuencias.name;
    final byLevel = source != EqSource.pink && level != null;
    return [
      for (final exercise in ExerciseRepository.instance.byModule(module))
        if (exercise.type == 'eq_band' &&
            exercise.tags['source'] == source.name &&
            (!byLevel || exercise.tags['level'] == '$level') &&
            ExerciseRepository.instance.isPlayable(exercise))
          exercise,
    ];
  }

  /// Next exercise; none repeats until the rest have come out.
  static Exercise? pick(
    EqSource source, {
    int? level,
    String? avoidId,
    Random? random,
  }) {
    final byLevel = source != EqSource.pink && level != null;
    return NoRepeatPicker.pick(
      'eq_${source.name}_${byLevel ? level : 0}',
      of(source, level: level),
      avoidId: avoidId,
      random: random,
    );
  }
}

/// Random pure-tone practice: which frequency (T1) and higher or lower (T2).
enum ToneDrill { frequency, compare }

abstract final class TonePractice {
  static String type(ToneDrill drill) => switch (drill) {
    ToneDrill.frequency => 'tone_frequency',
    ToneDrill.compare => 'tone_compare',
  };

  static String title(ToneDrill drill) => switch (drill) {
    ToneDrill.frequency => 'Frecuencia del tono',
    ToneDrill.compare => '¿Más agudo o más grave?',
  };

  static String detail(ToneDrill drill) => switch (drill) {
    ToneDrill.frequency =>
      'Escucha un tono puro e identifica su frecuencia, de 63 Hz a 16 kHz.',
    ToneDrill.compare =>
      'Escucha dos tonos seguidos y di si el segundo sube o baja.',
  };

  /// Levels of the frequency drill: octaves, then third-octave bands.
  static LevelLadder? ladder(ToneDrill drill) =>
      drill == ToneDrill.frequency ? LevelLadder.tones : null;

  static String levelDetail(int level) => level == 1
      ? 'Bandas de octava, de 63 Hz a 16 kHz.'
      : 'Tercios de octava: frecuencias vecinas, más cerca entre sí.';

  /// Exercises of [drill]; with [level], only that level (frequency drill).
  static List<Exercise> of(ToneDrill drill, {int? level}) {
    final module = OnboardingOption.ecualizacionFrecuencias.name;
    return [
      for (final exercise in ExerciseRepository.instance.byModule(module))
        if (exercise.type == type(drill) &&
            (level == null || exercise.tags['level'] == '$level') &&
            ExerciseRepository.instance.isPlayable(exercise) &&
            MockSession.allowsAccess(exercise.access))
          exercise,
    ];
  }

  /// Next exercise; none repeats until the rest have come out.
  static Exercise? pick(
    ToneDrill drill, {
    int? level,
    String? avoidId,
    Random? random,
  }) {
    return NoRepeatPicker.pick(
      'tone_${drill.name}_${level ?? 0}',
      of(drill, level: level),
      avoidId: avoidId,
      random: random,
    );
  }
}

/// EQ Inicial: one play in which something changes halfway and comes back
/// (30 Dec 2026), among the exercises the current user has unlocked.
abstract final class EqInitialPractice {
  static List<Exercise> unlocked() => [
    for (final exercise in ExerciseRepository.instance.byModule(
      OnboardingOption.ecualizacionFrecuencias.name,
    ))
      if (exercise.type == 'eq_change' &&
          ExerciseRepository.instance.isPlayable(exercise) &&
          MockSession.allowsAccess(exercise.access))
        exercise,
  ];

  /// None repeats until the rest have come out.
  static Exercise? pick({String? avoidId, Random? random}) =>
      NoRepeatPicker.pick(
        'eq_change',
        unlocked(),
        avoidId: avoidId,
        random: random,
      );
}

/// The former EQ Inicial, "Versión A / Versión B". Retired from the app on
/// 30 Dec 2026; its screen and exercises stay in the code, not shown.
abstract final class EqComparePractice {
  static List<Exercise> _module() {
    return ExerciseRepository.instance.byModule(
      OnboardingOption.ecualizacionFrecuencias.name,
    );
  }

  static List<Exercise> unlocked() {
    return [
      for (final exercise in _module())
        if (exercise.type == 'ab_compare' &&
            ExerciseRepository.instance.isPlayable(exercise) &&
            MockSession.allowsAccess(exercise.access))
          exercise,
    ];
  }

  /// Index inside the EQ module, which is what the exercise screen reads.
  /// None repeats until the rest have come out.
  static int? pickIndex({String? avoidId, Random? random}) {
    final picked = NoRepeatPicker.pick(
      'eq_initial',
      unlocked(),
      avoidId: avoidId,
      random: random,
    );
    if (picked == null) return null;
    final index = _module().indexWhere((item) => item.id == picked.id);
    return index < 0 ? null : index;
  }
}
