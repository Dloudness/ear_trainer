import 'dart:math';

import '../../../core/session/mock_session.dart';
import 'eq_practice.dart';
import 'musical_pool.dart';
import 'practice_levels.dart';
import 'sound_design_practice.dart';

/// Every practice of the app and the path they open in.
///
/// A practice is complete with [MockSession.levelNeeded] right answers among
/// the latest [MockSession.levelWindow] at its first level (the whole
/// practice, when it has no levels). Completing one opens the next of its
/// section; until then the next one is shown shaded, so the listener knows
/// it is there. With Premium everything is open.
enum Practice {
  // Frecuencias
  eqInitial('EQ Inicial', 'eq_initial'),
  toneFrequency('Frecuencia del tono', 'tone_frequency'),
  toneCompare('¿Más agudo o más grave?', 'tone_compare'),
  pink('Ruido rosa', 'pink'),
  filters('Filtros', 'eq_filters'),
  shelves('Shelves', 'eq_shelves'),
  resonances('Resonancias', 'eq_resonances'),
  problems('Problemas de voz y guitarra', 'eq_problems'),
  // Musical
  intervals('Intervalos', 'intervals'),
  tuning('Afinación', 'pitch_tuning'),
  tuningContext('Afinación en contexto', 'tuning_context'),
  chords('Acordes', 'chords'),
  // Diseño sonoro
  ambience('¿Qué ambiente es?', 'sd_ambience'),
  compression('¿Natural o comprimida?', 'sd_compression'),
  continuity('¿Se nota el corte?', 'sd_continuity'),
  distance('¿Cerca o lejos?', 'sd_distance'),
  take('¿Qué ajustarías en esta toma?', 'sd_take');

  const Practice(this.title, this.progressId);

  final String title;

  /// Key of the saved progress; the same as its [LevelLadder], if any.
  final String progressId;

  static Practice ofEq(EqSource source) => switch (source) {
    EqSource.music || EqSource.pink => pink,
    EqSource.filter => filters,
    EqSource.shelf => shelves,
    EqSource.resonance => resonances,
    EqSource.problem => problems,
  };

  static Practice ofTone(ToneDrill drill) => switch (drill) {
    ToneDrill.frequency => toneFrequency,
    ToneDrill.compare => toneCompare,
  };

  static Practice ofPool(MusicalPool pool) => switch (pool) {
    MusicalPool.intervals => intervals,
    MusicalPool.chords => chords,
    MusicalPool.tuning => tuning,
    MusicalPool.tuningContext => tuningContext,
  };

  static Practice ofSound(SoundDesignDrill drill) => switch (drill) {
    SoundDesignDrill.ambience => ambience,
    SoundDesignDrill.compression => compression,
    SoundDesignDrill.continuity => continuity,
    SoundDesignDrill.distance => distance,
    SoundDesignDrill.take => take,
  };

  /// The practice that has to be completed first. The ones that are only
  /// Premium (¿Qué ajustarías en esta toma?) are not in the path.
  Practice? get requires => switch (this) {
    pink => eqInitial,
    filters => pink,
    shelves => filters,
    resonances => shelves,
    problems => resonances,
    tuning => intervals,
    tuningContext => tuning,
    continuity => ambience,
    distance => continuity,
    _ => null,
  };

  /// The practice this one opens, if any.
  Practice? get opens {
    for (final practice in values) {
      if (practice.requires == this) return practice;
    }
    return null;
  }

  bool get isComplete => MockSession.levelOf(progressId) > 1;

  /// Whether it can be practised, as far as the path goes. What was already
  /// started stays open.
  bool get isOpen {
    final before = requires;
    return before == null ||
        MockSession.hasPremium ||
        before.isComplete ||
        isComplete ||
        MockSession.levelRecentOf(progressId).isNotEmpty;
  }

  /// Right answers in a row, per practice, while the app is open.
  static final _streaks = <Practice, int>{};

  static void resetStreaks() => _streaks.clear();

  /// Saves an answer and says what it changed. [ladder] and [level] only
  /// for practices with levels.
  Future<PracticeOutcome> record({
    required bool correct,
    LevelLadder? ladder,
    int? level,
  }) async {
    final streak = correct ? (_streaks[this] ?? 0) + 1 : 0;
    _streaks[this] = streak;
    final wasComplete = isComplete;
    final wasOpen = opens?.isOpen ?? true;
    final played = ladder == null ? 1 : level ?? 1;
    final top = ladder?.maxLevel ?? 2;
    final unlocked = await MockSession.recordLevelResult(
      ladder: progressId,
      maxLevel: top,
      level: played,
      correct: correct,
    );
    final opened = !wasComplete && isComplete && !wasOpen ? opens : null;
    return PracticeOutcome(
      unlockedLevel: ladder == null ? null : unlocked,
      completed: !wasComplete && isComplete,
      notice: _notice(
        correct: correct,
        streak: streak,
        ladder: ladder,
        level: played,
        unlocked: unlocked,
        top: top,
        opened: opened,
      ),
    );
  }

  ProgressNotice? _notice({
    required bool correct,
    required int streak,
    required LevelLadder? ladder,
    required int level,
    required int? unlocked,
    required int top,
    required Practice? opened,
  }) {
    final premium = MockSession.hasPremium;
    if (unlocked != null) {
      final door = opened == null ? null : 'Se abrió "${opened.title}".';
      if (ladder == null) {
        return ProgressNotice(
          NoticeKind.unlocked,
          '¡Práctica completa!',
          door ?? 'Completaste "$title".',
        );
      }
      final next = ladder.name(unlocked);
      return premium
          ? ProgressNotice(
              NoticeKind.unlocked,
              '¡Subiste a $next!',
              ['El siguiente ejercicio ya es de ese nivel.', ?door].join(' '),
            )
          : ProgressNotice(
              NoticeKind.unlocked,
              '¡Completaste ${ladder.name(level)}!',
              [?door, 'El nivel $next te espera en Premium.'].join(' '),
            );
    }
    // How far the goal is, if this answer counts toward one.
    final pending = level == MockSession.levelOf(progressId) && level < top;
    final missing = pending ? _missing : null;
    final next = opens;
    final door = next == null || next.isOpen
        ? ''
        : ' y se abre "${next.title}"';
    final goal = ladder == null
        ? 'completas esta práctica$door'
        : premium
        ? 'subes a ${ladder.name(level + 1)}'
        : 'completas ${ladder.name(level)}$door';
    final ahead = switch (missing) {
      1 => 'Si aciertas la siguiente, $goal.',
      2 => 'Con dos aciertos más, $goal.',
      _ => null,
    };
    if (!correct) {
      // A mistake is only answered with good news: the goal is still close.
      return missing == 1
          ? ProgressNotice(NoticeKind.close, 'Sigues muy cerca', ahead)
          : null;
    }
    if (streak >= 3) {
      return ProgressNotice(NoticeKind.streak, switch (streak) {
        3 => '¡Bien! Llevas 3 seguidas',
        4 => '¡4 seguidas! Sigue así',
        _ => '¡$streak seguidas! Qué oído',
      }, ahead);
    }
    return switch (missing) {
      1 => ProgressNotice(NoticeKind.close, '¡Ya casi!', ahead),
      2 => ProgressNotice(NoticeKind.close, '¡Vas muy bien!', ahead),
      _ => const ProgressNotice(NoticeKind.right, '¡Acertaste!'),
    };
  }

  /// Right answers in a row still needed to reach the goal.
  int get _missing {
    var recent = MockSession.levelRecentOf(progressId);
    for (var k = 1; k <= MockSession.levelNeeded; k++) {
      recent = [...recent, true];
      recent = recent.sublist(max(0, recent.length - MockSession.levelWindow));
      if (recent.where((ok) => ok).length >= MockSession.levelNeeded) return k;
    }
    return MockSession.levelNeeded;
  }
}

/// What an answer changed.
class PracticeOutcome {
  const PracticeOutcome({
    this.unlockedLevel,
    this.completed = false,
    this.notice,
  });

  final int? unlockedLevel;
  final bool completed;

  /// Floats between the answer and the result, or null.
  final ProgressNotice? notice;

  /// What stays written on the result: only a level or a practice that just
  /// opened.
  String? get note {
    final notice = this.notice;
    if (notice?.kind != NoticeKind.unlocked) return null;
    return [notice!.title, ?notice.message].join(' ');
  }
}

enum NoticeKind { right, streak, close, unlocked }

/// A short, encouraging line about the listener's progress.
class ProgressNotice {
  const ProgressNotice(this.kind, this.title, [this.message]);

  final NoticeKind kind;
  final String title;
  final String? message;
}
