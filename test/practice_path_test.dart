import 'package:ear_trainer/core/session/mock_session.dart';
import 'package:ear_trainer/features/exercises/data/exercise_repository.dart';
import 'package:ear_trainer/features/modules/models/practice_levels.dart';
import 'package:ear_trainer/features/modules/models/practice_path.dart';
import 'package:ear_trainer/features/modules/models/sound_design_practice.dart';
import 'package:ear_trainer/features/modules/presentation/screens/eq_band_exercise_screen.dart';
import 'package:ear_trainer/features/modules/presentation/screens/sound_design_screen.dart';
import 'package:ear_trainer/features/modules/presentation/widgets/floating_notice.dart';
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
      expect(last.note, '¡Práctica completa! Se abrió "¿Se nota el corte?".');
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
    Future<String?> answer(bool correct) async {
      final outcome = await Practice.filters.record(
        correct: correct,
        ladder: LevelLadder.filters,
        level: 1,
      );
      final notice = outcome.notice;
      // Only what just opened stays written on the result.
      expect(outcome.note != null, notice?.kind == NoticeKind.unlocked);
      return notice == null ? null : [notice.title, ?notice.message].join(' ');
    }

    MockSession.hasPremium = true;
    expect(await answer(false), isNull);
    expect(await answer(true), '¡Acertaste!');
    expect(await answer(true), '¡Acertaste!');
    expect(
      await answer(true),
      '¡Bien! Llevas 3 seguidas Con dos aciertos más, subes a Intermedio.',
    );
    expect(
      await answer(true),
      '¡4 seguidas! Sigue así Si aciertas la siguiente, subes a Intermedio.',
    );
    expect(LevelLadder.filters.unlocked, 1);
    expect(await answer(true), startsWith('¡Subiste a Intermedio!'));
    expect(LevelLadder.filters.unlocked, 2);
  });

  test('a mistake one step away still says it is close', () async {
    for (var i = 0; i < 4; i++) {
      await Practice.filters.record(
        correct: true,
        ladder: LevelLadder.filters,
        level: 1,
      );
    }
    final miss = await Practice.filters.record(
      correct: false,
      ladder: LevelLadder.filters,
      level: 1,
    );
    expect(miss.notice!.title, 'Sigues muy cerca');
    expect(miss.notice!.message, startsWith('Si aciertas la siguiente'));
  });

  testWidgets('the floating notice leaves on its own, or with a tap', (
    tester,
  ) async {
    var done = 0;
    Widget app(Key key) => MaterialApp(
      home: FloatingNotice(
        key: key,
        notice: const ProgressNotice(NoticeKind.streak, '¡Bien!', 'Sigue así'),
        onDone: () => done++,
      ),
    );
    await tester.pumpWidget(app(const ValueKey(1)));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('¡Bien!'), findsOneWidget);
    expect(done, 0);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(done, 1);

    await tester.pumpWidget(app(const ValueKey(2)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('¡Bien!'));
    await tester.pumpAndSettle();
    expect(done, 2);
    await tester.pumpWidget(const SizedBox());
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
