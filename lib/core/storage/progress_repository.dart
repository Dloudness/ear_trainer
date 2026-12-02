import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class CompletedExerciseRecord {
  const CompletedExerciseRecord({
    required this.id,
    required this.correct,
    required this.attempts,
    required this.completedAt,
  });

  final String id;
  final bool correct;
  final int attempts;
  final DateTime completedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'correct': correct,
    'attempts': attempts,
    'completedAt': completedAt.toIso8601String(),
  };

  factory CompletedExerciseRecord.fromJson(Map<String, dynamic> json) {
    return CompletedExerciseRecord(
      id: json['id'] as String,
      correct: json['correct'] as bool? ?? false,
      attempts: json['attempts'] as int? ?? 1,
      completedAt:
          DateTime.tryParse(json['completedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  CompletedExerciseRecord copyWith({
    bool? correct,
    int? attempts,
    DateTime? completedAt,
  }) {
    return CompletedExerciseRecord(
      id: id,
      correct: correct ?? this.correct,
      attempts: attempts ?? this.attempts,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

class ProgressSnapshot {
  const ProgressSnapshot({
    this.exercises = const [],
    this.xp = 0,
    this.streakDays = 0,
    this.lastActivityDate,
    this.hasCompletedDemo = false,
    this.trainingFocus,
    this.isLoggedIn = false,
    this.isGuest = false,
    this.hasPremium = false,
    this.trainingLevel,
    this.seenIntervalContext = false,
    this.seenChordContext = false,
    this.seenEqContext = false,
    this.seenToneContext = false,
    this.seenTuningContext = false,
    this.levels = const {},
    this.levelRecent = const {},
    this.seenIntros = const {},
    this.userName,
    this.userEmail,
    this.listeningDevice,
  });

  final List<CompletedExerciseRecord> exercises;
  final int xp;
  final int streakDays;
  final String? lastActivityDate;
  final bool hasCompletedDemo;
  final String? trainingFocus;
  final bool isLoggedIn;
  final bool isGuest;
  final bool hasPremium;
  final String? trainingLevel;
  final bool seenIntervalContext;
  final bool seenChordContext;
  final bool seenEqContext;
  final bool seenToneContext;
  final bool seenTuningContext;

  /// Highest level unlocked per ladder (pink noise, tuning, tones…).
  /// A missing ladder is at level 1.
  final Map<String, int> levels;

  /// Latest answers (up to 6) given at the highest level of each ladder,
  /// oldest first.
  final Map<String, List<bool>> levelRecent;

  /// Introductions (listening references) already shown, by id.
  final Set<String> seenIntros;

  /// Name and email given when registering (mock account, local only).
  final String? userName;
  final String? userEmail;

  /// Where the listener plays the exercises: phone, headphones or monitors
  /// (null until asked).
  final String? listeningDevice;

  ProgressSnapshot copyWith({
    List<CompletedExerciseRecord>? exercises,
    int? xp,
    int? streakDays,
    String? lastActivityDate,
    bool? hasCompletedDemo,
    String? trainingFocus,
    bool? isLoggedIn,
    bool? isGuest,
    bool? hasPremium,
    String? trainingLevel,
    bool? seenIntervalContext,
    bool? seenChordContext,
    bool? seenEqContext,
    bool? seenToneContext,
    bool? seenTuningContext,
    Map<String, int>? levels,
    Map<String, List<bool>>? levelRecent,
    Set<String>? seenIntros,
    String? userName,
    String? userEmail,
    String? listeningDevice,
  }) {
    return ProgressSnapshot(
      exercises: exercises ?? this.exercises,
      xp: xp ?? this.xp,
      streakDays: streakDays ?? this.streakDays,
      lastActivityDate: lastActivityDate ?? this.lastActivityDate,
      hasCompletedDemo: hasCompletedDemo ?? this.hasCompletedDemo,
      trainingFocus: trainingFocus ?? this.trainingFocus,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isGuest: isGuest ?? this.isGuest,
      hasPremium: hasPremium ?? this.hasPremium,
      trainingLevel: trainingLevel ?? this.trainingLevel,
      seenIntervalContext: seenIntervalContext ?? this.seenIntervalContext,
      seenChordContext: seenChordContext ?? this.seenChordContext,
      seenEqContext: seenEqContext ?? this.seenEqContext,
      seenToneContext: seenToneContext ?? this.seenToneContext,
      seenTuningContext: seenTuningContext ?? this.seenTuningContext,
      levels: levels ?? this.levels,
      levelRecent: levelRecent ?? this.levelRecent,
      seenIntros: seenIntros ?? this.seenIntros,
      userName: userName ?? this.userName,
      userEmail: userEmail ?? this.userEmail,
      listeningDevice: listeningDevice ?? this.listeningDevice,
    );
  }
}

/// Local persistence for exercise results, XP and daily streak.
class ProgressRepository {
  ProgressRepository();

  static const _kExercises = 'progress.exercises';
  static const _kXp = 'progress.xp';
  static const _kStreak = 'progress.streakDays';
  static const _kLastActivity = 'progress.lastActivityDate';
  static const _kHasCompletedDemo = 'progress.hasCompletedDemo';
  static const _kTrainingFocus = 'progress.trainingFocus';
  static const _kIsLoggedIn = 'progress.isLoggedIn';
  static const _kIsGuest = 'progress.isGuest';
  static const _kHasPremium = 'progress.hasPremium';
  static const _kTrainingLevel = 'progress.trainingLevel';
  static const _kSeenIntervalContext = 'progress.seenIntervalContext';
  static const _kSeenChordContext = 'progress.seenChordContext';
  static const _kSeenEqContext = 'progress.seenEqContext';
  static const _kSeenToneContext = 'progress.seenToneContext';
  static const _kSeenTuningContext = 'progress.seenTuningContext';
  static const _kLevelPrefix = 'progress.level.';
  static const _kLevelRecentPrefix = 'progress.levelRecent.';
  static const _kSeenIntros = 'progress.seenIntros';
  static const _kUserName = 'progress.userName';
  static const _kUserEmail = 'progress.userEmail';
  static const _kListeningDevice = 'progress.listeningDevice';

  Future<ProgressSnapshot> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kExercises) ?? const [];
    final exercises = raw
        .map((item) {
          try {
            final decoded = jsonDecode(item);
            if (decoded is Map<String, dynamic>) {
              return CompletedExerciseRecord.fromJson(decoded);
            }
            if (decoded is Map) {
              return CompletedExerciseRecord.fromJson(
                decoded.cast<String, dynamic>(),
              );
            }
          } catch (_) {}
          return null;
        })
        .whereType<CompletedExerciseRecord>()
        .toList();

    return ProgressSnapshot(
      exercises: exercises,
      xp: prefs.getInt(_kXp) ?? 0,
      streakDays: prefs.getInt(_kStreak) ?? 0,
      lastActivityDate: prefs.getString(_kLastActivity),
      hasCompletedDemo: prefs.getBool(_kHasCompletedDemo) ?? false,
      trainingFocus: prefs.getString(_kTrainingFocus),
      isLoggedIn: prefs.getBool(_kIsLoggedIn) ?? false,
      isGuest: prefs.getBool(_kIsGuest) ?? false,
      hasPremium: prefs.getBool(_kHasPremium) ?? false,
      trainingLevel: prefs.getString(_kTrainingLevel),
      seenIntervalContext: prefs.getBool(_kSeenIntervalContext) ?? false,
      seenChordContext: prefs.getBool(_kSeenChordContext) ?? false,
      seenEqContext: prefs.getBool(_kSeenEqContext) ?? false,
      seenToneContext: prefs.getBool(_kSeenToneContext) ?? false,
      seenTuningContext: prefs.getBool(_kSeenTuningContext) ?? false,
      levels: {
        for (final key in prefs.getKeys())
          if (key.startsWith(_kLevelPrefix))
            key.substring(_kLevelPrefix.length): prefs.getInt(key) ?? 1,
      },
      levelRecent: {
        for (final key in prefs.getKeys())
          if (key.startsWith(_kLevelRecentPrefix))
            key.substring(_kLevelRecentPrefix.length): [
              for (final mark in (prefs.getString(key) ?? '').split(''))
                mark == '1',
            ],
      },
      seenIntros: {...?prefs.getStringList(_kSeenIntros)},
      userName: prefs.getString(_kUserName),
      userEmail: prefs.getString(_kUserEmail),
      listeningDevice: prefs.getString(_kListeningDevice),
    );
  }

  Future<void> save(ProgressSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _kExercises,
      snapshot.exercises.map((e) => jsonEncode(e.toJson())).toList(),
    );
    await prefs.setInt(_kXp, snapshot.xp);
    await prefs.setInt(_kStreak, snapshot.streakDays);
    if (snapshot.lastActivityDate == null) {
      await prefs.remove(_kLastActivity);
    } else {
      await prefs.setString(_kLastActivity, snapshot.lastActivityDate!);
    }
    await prefs.setBool(_kHasCompletedDemo, snapshot.hasCompletedDemo);
    await prefs.setBool(_kIsLoggedIn, snapshot.isLoggedIn);
    await prefs.setBool(_kIsGuest, snapshot.isGuest);
    await prefs.setBool(_kHasPremium, snapshot.hasPremium);
    if (snapshot.trainingLevel == null) {
      await prefs.remove(_kTrainingLevel);
    } else {
      await prefs.setString(_kTrainingLevel, snapshot.trainingLevel!);
    }
    await prefs.setBool(_kSeenIntervalContext, snapshot.seenIntervalContext);
    await prefs.setBool(_kSeenChordContext, snapshot.seenChordContext);
    await prefs.setBool(_kSeenEqContext, snapshot.seenEqContext);
    await prefs.setBool(_kSeenToneContext, snapshot.seenToneContext);
    await prefs.setBool(_kSeenTuningContext, snapshot.seenTuningContext);
    await prefs.setStringList(_kSeenIntros, snapshot.seenIntros.toList());
    if (snapshot.listeningDevice != null) {
      await prefs.setString(_kListeningDevice, snapshot.listeningDevice!);
    }
    for (final entry in snapshot.levels.entries) {
      await prefs.setInt('$_kLevelPrefix${entry.key}', entry.value);
    }
    for (final entry in snapshot.levelRecent.entries) {
      await prefs.setString(
        '$_kLevelRecentPrefix${entry.key}',
        entry.value.map((correct) => correct ? '1' : '0').join(),
      );
    }
    if (snapshot.trainingFocus == null) {
      await prefs.remove(_kTrainingFocus);
    } else {
      await prefs.setString(_kTrainingFocus, snapshot.trainingFocus!);
    }
    if (snapshot.userName != null) {
      await prefs.setString(_kUserName, snapshot.userName!);
    }
    if (snapshot.userEmail != null) {
      await prefs.setString(_kUserEmail, snapshot.userEmail!);
    }
  }
}
