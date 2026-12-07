import 'package:ear_trainer/core/session/mock_session.dart';
import 'package:ear_trainer/features/exercises/data/exercise_repository.dart';
import 'package:ear_trainer/features/modules/models/practice_levels.dart';
import 'package:ear_trainer/features/modules/models/practice_path.dart';
import 'package:ear_trainer/features/modules/models/sound_design_practice.dart';
import 'package:ear_trainer/features/modules/presentation/screens/eq_band_exercise_screen.dart';
import 'package:ear_trainer/features/modules/presentation/screens/sound_design_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => ExerciseRepository.instance.load());

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'progress.listeningDevice': 'headphones',
    });
    await MockSession.load();
    MockSession.hasPremium = false;
    Practice.resetStreaks();
    NoRepeatPicker.reset();
  });
  tearDown(() => MockSession.hasPremium = false);

  test(
    'completing a practice opens the next one, and Premium opens all',
    () async {
      expect(Practice.ambience.isOpen, isTrue);
      expect(Practice.compression.isOpen, isTrue);
      expect(Practice.continuity.isOpen, isFalse);
      expect(Practice.distance.isOpen, isFalse);
      expect(Practice.pink.isOpen, isFalse);
      expect(Practice.tuning.isOpen, isFalse);
      MockSession.hasPremium = true;
      expect(Practice.values.every((p) => p.isOpen), isTrue);
      MockSession.hasPremium = false;

      PracticeOutcome? last;
      for (var i = 0; i < 5; i++) {
        last = await Practice.ambience.record(correct: true);
      }
      expect(last!.completed, isTrue);
      expect(
        last.note,
        '¡Completaste "¿Qué ambiente es?"! Se abrió "¿Se nota el corte?".',
      );
      expect(Practice.continuity.isOpen, isTrue);
      expect(Practice.distance.isOpen, isFalse);
    },
  );

  test('the path has no dead ends without Premium', () {
    // Everything a free listener must complete has free exercises.
    for (final drill in SoundDesignDrill.values) {
      if (Practice.ofSound(drill).opens == null) continue;
      expect(
        SoundDesignPractice.of(drill).length,
        greaterThanOrEqualTo(MockSession.levelNeeded),
        reason: drill.name,
      );
    }
  });

  test('the notes tell the truth about streaks and the next level', () async {
    Future<String?> answer(bool correct) async =>
        (await Practice.filters.record(
          correct: correct,
          ladder: LevelLadder.filters,
          level: 1,
        )).note;
    MockSession.hasPremium = true;
    expect(await answer(true), isNull);
    expect(await answer(true), isNull);
    expect(
      await answer(true),
      'Bien, llevas 3 seguidas. Estás cerca: con dos aciertos más, subes a Intermedio.',
    );
    expect(
      await answer(true),
      'Bien, llevas 4 seguidas. Si aciertas la siguiente, subes a Intermedio.',
    );
    // A mistake cuts the streak, but 4 of 5 is still one away.
    expect(
      await answer(false),
      'Si aciertas la siguiente, subes a Intermedio.',
    );
    expect(LevelLadder.filters.unlocked, 1);
    expect(await answer(true), contains('Desbloqueaste Intermedio'));
    expect(LevelLadder.filters.unlocked, 2);
  });

  test('without Premium the take is a pair to try, then the plans', () async {
    final first = SoundDesignPractice.pick(SoundDesignDrill.take, level: 1)!;
    await MockSession.recordExerciseResult(exerciseId: first.id, correct: true);
    final second = SoundDesignPractice.pick(SoundDesignDrill.take, level: 1)!;
    expect(second.id, isNot(first.id));
    await MockSession.recordExerciseResult(
      exerciseId: second.id,
      correct: false,
    );
    expect(SoundDesignPractice.pick(SoundDesignDrill.take, level: 1), isNull);
    expect(SoundDesignPractice.isLocked(SoundDesignDrill.take), isTrue);
    MockSession.hasPremium = true;
    expect(SoundDesignPractice.isLocked(SoundDesignDrill.take), isFalse);
  });

  testWidgets('shaded practices say what opens them', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: SoundDesignScreen()));
    await tester.pump();
    expect(find.text('¿Se nota el corte?'), findsOneWidget);
    expect(
      find.text('Completa "¿Qué ambiente es?" para abrirla.'),
      findsOneWidget,
    );
    expect(
      find.text('Completa "¿Se nota el corte?" para abrirla.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the answer screen shows what was chosen', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final exercise = SoundDesignPractice.all(SoundDesignDrill.continuity).first;
    final wrong = exercise.options.firstWhere((o) => o.id != exercise.correct);
    await tester.pumpWidget(
      MaterialApp(
        home: EqBandExerciseScreen.soundDesign(
          drill: SoundDesignDrill.continuity,
          exercise: exercise,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text(wrong.label));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Elegiste: ${wrong.label}'), findsOneWidget);
    expect(
      find.textContaining('Era: ${exercise.labelOf(exercise.correct)}'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
