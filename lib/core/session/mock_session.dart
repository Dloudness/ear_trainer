import '../../features/home/data/home_mock_data.dart';
import '../../features/home/models/training_module.dart';
import '../../features/modules/models/module_exercise_catalog.dart';
import '../../features/onboarding/models/onboarding_option.dart';
import '../router/app_routes.dart';
import '../storage/progress_repository.dart';

class ContinueTrainingInfo {
  const ContinueTrainingInfo({
    required this.title,
    required this.route,
    required this.accuracyPercent,
    required this.completedCount,
    required this.totalCount,
    required this.hasHistory,
  });

  final String title;
  final String route;
  final int accuracyPercent;
  final int completedCount;
  final int totalCount;
  final bool hasHistory;
}

/// Session state. Progress and account flags persist in shared preferences.
class MockSession {
  MockSession._();

  static final ProgressRepository _progressRepository = ProgressRepository();
  static ProgressSnapshot _progress = const ProgressSnapshot();

  static bool isLoggedIn = false;
  static bool isGuest = false;
  static bool hasPremium = false;
  static const premiumInviteCode = 'OIDO-PREMIUM';
  static bool hasCompletedDemo = false;
  static bool hasUsedFreeDailyChallenge = false;
  static bool showLoginPromptAfterChallenge = false;
  static String? trainingFocus;

  /// Name given when registering; empty until then.
  static String get displayName => _progress.userName?.trim() ?? '';

  /// Answer records, oldest and newest alike, for the progress advisor.
  static List<CompletedExerciseRecord> get records => _progress.exercises;

  static bool loginPromptDismissed = false;

  static int get streakDays => _progress.streakDays;
  static int get xp => _progress.xp;
  static List<CompletedExerciseRecord> get completedExercises =>
      List.unmodifiable(_progress.exercises);

  static int get completedExerciseCount => _progress.exercises.length;

  /// Answers a visitor without an account may give. Every answer counts,
  /// also when an exercise comes out again.
  static const freeExerciseLimit = 5;

  /// Every answer given, repeats included.
  static int get answersGiven =>
      _progress.exercises.fold(0, (sum, record) => sum + record.attempts);

  /// True once a visitor without an account has used up the free
  /// exercises; the next one asks them to register.
  static bool get reachedFreeLimit =>
      !hasAccount && !hasPremium && answersGiven >= freeExerciseLimit;

  static int get globalAccuracyPercent => _accuracyPercent(_progress.exercises);

  static int get achievements => completedExerciseCount;

  static int get trainingConsistency => globalAccuracyPercent;

  static ContinueTrainingInfo get continueTraining {
    final last = _latestExercise;
    if (last == null) {
      final route = _routeForFocus() ?? AppRoutes.moduleFrecuencias;
      final moduleId = _moduleIdForRoute(route) ?? 'frecuencias';
      return ContinueTrainingInfo(
        title: 'Empieza tu primer ejercicio',
        route: route,
        accuracyPercent: 0,
        completedCount: 0,
        totalCount: _totalExercisesForModule(moduleId),
        hasHistory: false,
      );
    }

    final moduleId = moduleIdForExercise(last.id);
    final module = HomeMockData.moduleById(moduleId);
    final records = _exercisesForModule(moduleId);
    final catalogTotal = _totalExercisesForModule(moduleId);

    return ContinueTrainingInfo(
      title: module?.title ?? 'Entrenamiento',
      route: module?.route ?? AppRoutes.moduleFrecuencias,
      accuracyPercent: _accuracyPercent(records),
      completedCount: records.length,
      totalCount: catalogTotal == 0 ? records.length : catalogTotal,
      hasHistory: true,
    );
  }

  static String get continueModuleTitle => continueTraining.title;

  static int get continueAccuracy => continueTraining.accuracyPercent;

  static List<TrainingModule> get homeModules {
    return HomeMockData.carouselModules
        .map(
          (module) =>
              module.copyWith(progress: accuracyForModule(module.id) / 100),
        )
        .toList();
  }

  static int accuracyForModule(String moduleId) {
    return _accuracyPercent(_exercisesForModule(moduleId));
  }

  static String moduleIdForExercise(String exerciseId) {
    if (exerciseId.startsWith('EQ_') || exerciseId.startsWith('ecualizacion')) {
      return 'frecuencias';
    }
    if (exerciseId.startsWith('REAL_') || exerciseId.startsWith('escucha')) {
      return 'escucha_real';
    }
    if (exerciseId.startsWith('DYN_') || exerciseId.startsWith('dinamica')) {
      return 'dinamica';
    }
    if (exerciseId.startsWith('TONE_')) return 'frecuencias';
    if (exerciseId.startsWith('MUS_') ||
        exerciseId.startsWith('PITCH_') ||
        exerciseId.startsWith('chord_') ||
        exerciseId.startsWith('interval_') ||
        exerciseId.startsWith('entrenamiento')) {
      return 'entrenamiento_musical';
    }
    return 'frecuencias';
  }

  static bool get isLightMode => hasCompletedDemo && !isLoggedIn;
  static bool get hasFullAccess => isLoggedIn;
  static bool get hasEnteredHub => hasCompletedDemo;

  static bool get canAttemptDailyChallenge =>
      hasFullAccess || !hasUsedFreeDailyChallenge;

  static bool get shouldShowLoginPrompt =>
      isLightMode && showLoginPromptAfterChallenge && !loginPromptDismissed;

  static bool get hasAccount => isLoggedIn && !isGuest;

  /// Onboarding level: beginner, intermediate, or advanced.
  /// A missing value is treated as beginner.
  static String get trainingLevel => _progress.trainingLevel ?? 'beginner';

  static bool get usesFullTrainingContext {
    return switch (trainingLevel.toLowerCase()) {
      'intermediate' || 'intermedio' || 'advanced' || 'avanzado' => false,
      _ => true,
    };
  }

  static bool hasSeenTrainingContext(String id) {
    return switch (id) {
      'chords' => _progress.seenChordContext,
      'eq' => _progress.seenEqContext,
      'tones' => _progress.seenToneContext,
      'tuning' => _progress.seenTuningContext,
      _ => _progress.seenIntervalContext,
    };
  }

  static Future<void> markTrainingContextSeen(String id) async {
    _progress = switch (id) {
      'chords' => _progress.copyWith(seenChordContext: true),
      'eq' => _progress.copyWith(seenEqContext: true),
      'tones' => _progress.copyWith(seenToneContext: true),
      'tuning' => _progress.copyWith(seenTuningContext: true),
      _ => _progress.copyWith(seenIntervalContext: true),
    };
    await _progressRepository.save(_progress);
  }

  /// Where the listener plays the exercises ('phone', 'headphones' or
  /// 'monitors'); null until asked. See ListeningDevice.
  static String? get listeningDevice => _progress.listeningDevice;

  static Future<void> setListeningDevice(String device) async {
    _progress = _progress.copyWith(listeningDevice: device);
    await _progressRepository.save(_progress);
  }

  /// Whether the listening introduction [id] (e.g. 'pink') was shown.
  static bool hasSeenIntro(String id) => _progress.seenIntros.contains(id);

  static Future<void> markIntroSeen(String id) async {
    if (hasSeenIntro(id)) return;
    _progress = _progress.copyWith(seenIntros: {..._progress.seenIntros, id});
    await _progressRepository.save(_progress);
  }

  /// Answers counted to unlock the next level of a ladder, and how many of
  /// them must be correct.
  static const levelWindow = 6;
  static const levelNeeded = 5;

  /// Highest level unlocked in [ladder] (see `LevelLadder`); 1 at first.
  static int levelOf(String ladder) => _progress.levels[ladder] ?? 1;

  /// Latest answers that count toward the next level of [ladder].
  static List<bool> levelRecentOf(String ladder) =>
      _progress.levelRecent[ladder] ?? const [];

  /// Records an answer given at [level] of [ladder]. Only answers at the
  /// highest unlocked level count. Returns the newly unlocked level, if any.
  static Future<int?> recordLevelResult({
    required String ladder,
    required int maxLevel,
    required int level,
    required bool correct,
  }) async {
    final top = levelOf(ladder);
    if (level != top || top >= maxLevel) return null;
    var recent = [...?_progress.levelRecent[ladder], correct];
    if (recent.length > levelWindow) {
      recent = recent.sublist(recent.length - levelWindow);
    }
    final unlocked = recent.where((item) => item).length >= levelNeeded;
    _progress = _progress.copyWith(
      levels: {..._progress.levels, ladder: unlocked ? top + 1 : top},
      levelRecent: {
        ..._progress.levelRecent,
        ladder: unlocked ? const [] : recent,
      },
    );
    await _progressRepository.save(_progress);
    return unlocked ? top + 1 : null;
  }

  static bool get dinamicaUnlocked => _progress.exercises.any(
    (item) => moduleIdForExercise(item.id) != 'dinamica',
  );

  static bool allowsAccess(String access) {
    return switch (access) {
      'free' => true,
      'account' => hasAccount || hasPremium,
      'premium' => hasPremium,
      _ => false,
    };
  }

  static Future<void> load() async {
    _progress = await _progressRepository.load();
    hasCompletedDemo = _progress.hasCompletedDemo;
    trainingFocus = _progress.trainingFocus;
    isLoggedIn = _progress.isLoggedIn;
    isGuest = _progress.isGuest;
    hasPremium = _progress.hasPremium;
    if (hasPremium && !hasAccount) {
      isLoggedIn = true;
      isGuest = false;
    }
  }

  static Future<void> recordExerciseResult({
    required String exerciseId,
    required bool correct,
  }) async {
    final now = DateTime.now();
    final records = [..._progress.exercises];
    final index = records.indexWhere((item) => item.id == exerciseId);

    if (index >= 0) {
      final current = records[index];
      records[index] = current.copyWith(
        correct: correct,
        attempts: current.attempts + 1,
        completedAt: now,
      );
    } else {
      records.add(
        CompletedExerciseRecord(
          id: exerciseId,
          correct: correct,
          attempts: 1,
          completedAt: now,
        ),
      );
    }

    _progress = _progress.copyWith(
      exercises: records,
      xp: _progress.xp + (correct ? 50 : 10),
      streakDays: _nextStreakDays(now),
      lastActivityDate: _dateKey(now),
    );
    await _progressRepository.save(_progress);
  }

  static int _nextStreakDays(DateTime now) {
    final today = _dateKey(now);
    final last = _progress.lastActivityDate;
    if (last == today) {
      return _progress.streakDays == 0 ? 1 : _progress.streakDays;
    }

    final yesterday = _dateKey(now.subtract(const Duration(days: 1)));
    if (last == yesterday) return _progress.streakDays + 1;
    return 1;
  }

  static String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static Future<void> completeDemo() async {
    hasCompletedDemo = true;
    _progress = _progress.copyWith(hasCompletedDemo: true);
    await _progressRepository.save(_progress);
  }

  static void completeFreeDailyChallenge() {
    if (isLightMode && !hasUsedFreeDailyChallenge) {
      hasUsedFreeDailyChallenge = true;
      showLoginPromptAfterChallenge = true;
    }
  }

  static void dismissLoginPrompt() {
    loginPromptDismissed = true;
  }

  static Future<void> signInAsGuest() async {
    isLoggedIn = true;
    isGuest = true;
    loginPromptDismissed = true;
    showLoginPromptAfterChallenge = false;
    await _saveAccount();
  }

  static Future<void> signIn({String? name, String? email}) async {
    isLoggedIn = true;
    isGuest = false;
    loginPromptDismissed = true;
    showLoginPromptAfterChallenge = false;
    hasCompletedDemo = true;
    _progress = _progress.copyWith(
      hasCompletedDemo: true,
      userName: name,
      userEmail: email,
    );
    await _saveAccount();
  }

  /// Sets or changes the name used to greet the listener.
  static Future<void> setUserName(String name) async {
    _progress = _progress.copyWith(userName: name.trim());
    await _progressRepository.save(_progress);
  }

  static Future<bool> redeemPremiumCode(String code) async {
    if (code.trim().toUpperCase() != premiumInviteCode) return false;
    hasPremium = true;
    isLoggedIn = true;
    isGuest = false;
    loginPromptDismissed = true;
    showLoginPromptAfterChallenge = false;
    await _saveAccount();
    return true;
  }

  static Future<void> _saveAccount() async {
    _progress = _progress.copyWith(
      isLoggedIn: isLoggedIn,
      isGuest: isGuest,
      hasPremium: hasPremium,
    );
    await _progressRepository.save(_progress);
  }

  static Future<void> setTrainingFocus(String focus) async {
    trainingFocus = focus;
    _progress = _progress.copyWith(trainingFocus: focus);
    await _progressRepository.save(_progress);
  }

  static CompletedExerciseRecord? get _latestExercise {
    if (_progress.exercises.isEmpty) return null;
    final sorted = [..._progress.exercises]
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return sorted.first;
  }

  static List<CompletedExerciseRecord> _exercisesForModule(String moduleId) {
    return _progress.exercises
        .where((item) => moduleIdForExercise(item.id) == moduleId)
        .toList();
  }

  static int _accuracyPercent(List<CompletedExerciseRecord> records) {
    if (records.isEmpty) return 0;
    final correct = records.where((item) => item.correct).length;
    return ((correct / records.length) * 100).round();
  }

  static int _totalExercisesForModule(String moduleId) {
    final category = switch (moduleId) {
      'frecuencias' => OnboardingOption.ecualizacionFrecuencias,
      'dinamica' => OnboardingOption.dinamicaCompresion,
      'escucha_real' => OnboardingOption.escuchaReal,
      'entrenamiento_musical' => OnboardingOption.entrenamientoMusical,
      _ => null,
    };
    if (category == null) return 0;
    return ModuleExerciseCatalog.forCategory(category).length;
  }

  static String? _moduleIdForRoute(String route) {
    for (final module in HomeMockData.carouselModules) {
      if (module.route == route) return module.id;
    }
    return null;
  }

  static String? _routeForFocus() {
    final focus = trainingFocus?.toLowerCase() ?? '';
    if (focus.contains('ecualiz') || focus.contains('frecuen')) {
      return AppRoutes.moduleFrecuencias;
    }
    if (focus.contains('dinám') || focus.contains('dinam')) {
      return AppRoutes.moduleDinamica;
    }
    if (focus.contains('musical')) {
      return AppRoutes.moduleMusical;
    }
    if (focus.contains('diseño') || focus.contains('diseno')) {
      return AppRoutes.moduleDisenoSonoro;
    }
    if (focus.contains('escucha')) {
      return AppRoutes.moduleEscuchaReal;
    }
    return null;
  }
}
