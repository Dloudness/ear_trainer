import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/audio/exercise_audio_player.dart';
import '../../../../core/auth/account_prompt.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/session/mock_session.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/option_choice_palette.dart';
import '../../../../core/widgets/exercise_typography.dart';
import '../../../../core/widgets/orb_player.dart';
import '../../../../core/widgets/option_choice_card.dart';
import '../../../../core/widgets/cinematic_screen.dart';
import '../../../home/presentation/widgets/module_neon_icon.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/premium_back_button.dart';
import '../../../exercises/data/exercise_repository.dart';
import '../../../exercises/models/exercise.dart';
import '../../../onboarding/models/onboarding_option.dart';
import '../../../modules/data/training_context.dart';
import '../../../modules/models/eq_practice.dart';
import '../../../modules/models/practice_path.dart';
import '../../../modules/presentation/widgets/answer_summary.dart';
import '../../../modules/presentation/widgets/floating_notice.dart';
import '../../../modules/presentation/widgets/training_context_dialog.dart';
import '../../models/category_demo_content.dart';
import '../../models/demo_experience_args.dart';
import '../../models/escucha_real_exercises.dart';
import '../../models/exercise_demo_mapper.dart';

enum _DemoPhase { intro, video, listen, feedback, reveal }

class DemoExperienceScreen extends StatefulWidget {
  const DemoExperienceScreen({
    super.key,
    this.category,
    this.exerciseIndex = 0,
    this.practice = false,
  });

  final OnboardingOption? category;
  final int exerciseIndex;
  final bool practice;

  @override
  State<DemoExperienceScreen> createState() => _DemoExperienceScreenState();
}

class _DemoExperienceScreenState extends State<DemoExperienceScreen>
    with TickerProviderStateMixin {
  _DemoPhase _phase = _DemoPhase.intro;
  String? _selectedOption;

  late final OnboardingOption _category;
  late CategoryDemoContent _content;
  late final ExerciseAudioPlayer _audioPlayer;
  late final Random _random;
  late int _exerciseIndex;
  VideoPlayerController? _videoController;
  late final AnimationController _pulseController;
  late final AnimationController _fadeController;
  late final Animation<double> _fade;
  late final Animation<double> _pulse;

  Timer? _mockPlaybackTimer;
  Timer? _resyncTimer;
  String? _mockPlayingOption;
  bool _mockPaused = false;
  int _mockPositionMs = 0;
  static const _mockDurationMs = 2200;
  static const _syncDrift = Duration(milliseconds: 150);
  bool _finishingPair = false;
  bool _sharedEndArmed = false;
  bool _holdingSync = false;
  final Map<String, int> _listenCounts = {};
  String _orbOption = 'A';

  bool get _listensUnlimited =>
      _selectedOption != null ||
      _phase == _DemoPhase.feedback ||
      _phase == _DemoPhase.reveal;

  bool _canPlay(String option) {
    if (_listensUnlimited) return true;
    if (_isPlaying(option) || _isPaused(option)) return true;
    return (_listenCounts[option] ?? 0) < ExerciseAudioPlayer.maxListens;
  }

  void _noteListen(String option, ListenAction action) {
    if (action != ListenAction.started || _listensUnlimited) return;
    _listenCounts[option] = (_listenCounts[option] ?? 0) + 1;
  }

  @override
  void initState() {
    super.initState();
    _category = widget.category ?? OnboardingOption.escuchaReal;
    _exerciseIndex = widget.exerciseIndex;
    if (widget.practice) _phase = _DemoPhase.listen;
    _random = Random();
    _content = _buildContentForCurrentExercise();
    _audioPlayer = ExerciseAudioPlayer()
      ..onPlaybackStateChanged = () {
        if (!mounted) return;
        _maybeFinishTogether();
        setState(() {});
      }
      ..onCompleted = () {
        if (!mounted || !_hasVideo) return;
        unawaited(_finishTogether());
      };
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fade = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
    _pulse = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _fadeController.forward();
    // Version A is heard first: start loading it now.
    final first = _content.audioAssetA;
    if (first != null) unawaited(_audioPlayer.preload(first));
    if (widget.practice && _isEqCategory) _prepareNext();
  }

  /// EQ Inicial practice: the next exercise, chosen ahead so its sounds
  /// download while this one is answered (the web loads audio on demand).
  int? _upcomingIndex;
  Timer? _prefetchTimer;

  void _prepareNext() {
    // Version B of this exercise right away, so switching A → B is instant.
    final second = _content.audioAssetB;
    if (second != null) ExerciseAudioPlayer.prefetch([second]);
    // Then, once this one had a head start, the next exercise (A and B).
    _prefetchTimer = Timer(const Duration(seconds: 2), () {
      final index = EqInitialPractice.pickIndex(avoidId: _currentExerciseId);
      _upcomingIndex = index;
      if (index == null) return;
      final exercises = ExerciseRepository.instance.byModule(
        OnboardingOption.ecualizacionFrecuencias.name,
      );
      if (index < exercises.length) {
        ExerciseAudioPlayer.prefetch(exercises[index].assetPaths);
      }
    });
  }

  @override
  void dispose() {
    _prefetchTimer?.cancel();
    _mockPlaybackTimer?.cancel();
    _resyncTimer?.cancel();
    _disposeVideo();
    _audioPlayer.dispose();
    _pulseController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  bool get _hasVideo => _content.videoAsset != null;

  Future<void> _initVideo() async {
    final asset = _content.videoAsset;
    if (asset == null) return;

    await _disposeVideo();
    final controller = VideoPlayerController.asset(AppAssets.bundle(asset));
    controller.addListener(_onVideoControllerTick);
    _videoController = controller;

    try {
      await controller.initialize();
      await controller.setVolume(0);
      await controller.setLooping(true);
      await controller.play();
    } catch (_) {
      await _disposeVideo();
    }

    if (mounted) setState(() {});
  }

  Future<void> _pauseVideo() async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;
    await controller.pause();
  }

  Future<void> _disposeVideo() async {
    _resyncTimer?.cancel();
    final controller = _videoController;
    _videoController = null;
    if (controller != null) {
      controller.removeListener(_onVideoControllerTick);
      await controller.pause();
      await controller.dispose();
    }
  }

  bool get _canSyncVideo {
    final video = _videoController;
    return _hasVideo && video != null && video.value.isInitialized;
  }

  VideoPlayerController? get _syncedVideo =>
      _canSyncVideo ? _videoController : null;

  void _onVideoControllerTick() {
    final video = _videoController;
    if (video != null &&
        video.value.isInitialized &&
        video.value.volume > 0.01) {
      unawaited(video.setVolume(0));
    }
    _maybeFinishTogether();
  }

  Duration? _sharedEnd() {
    final video = _syncedVideo;
    if (video == null) return null;
    final audioDuration = _audioPlayer.snapshot.duration;
    final videoDuration = video.value.duration;
    if (audioDuration <= Duration.zero || videoDuration <= Duration.zero) {
      return null;
    }
    return audioDuration < videoDuration ? audioDuration : videoDuration;
  }

  void _maybeFinishTogether() {
    if (_holdingSync ||
        _finishingPair ||
        !_sharedEndArmed ||
        _phase != _DemoPhase.listen) {
      return;
    }
    final video = _syncedVideo;
    final snap = _audioPlayer.snapshot;
    if (video == null) return;
    if (!snap.isPlaying && !video.value.isPlaying) return;
    final end = _sharedEnd();
    if (end == null || end.inMilliseconds <= 0) return;

    final limit = end - const Duration(milliseconds: 60);
    if (limit <= Duration.zero) return;
    final audioNearEnd =
        snap.position >= limit - const Duration(milliseconds: 200);
    if (!audioNearEnd) return;

    final audioHit = snap.isPlaying && snap.position >= limit;
    final videoHit =
        video.value.isPlaying &&
        (video.value.isCompleted || video.value.position >= limit);
    if (!audioHit && !videoHit) return;
    unawaited(_finishTogether());
  }

  Future<void> _finishTogether() async {
    if (_finishingPair || _phase != _DemoPhase.listen) return;
    _finishingPair = true;
    _sharedEndArmed = false;
    _resyncTimer?.cancel();
    final video = _videoController;
    if (video != null && video.value.isInitialized) {
      await video.pause();
      await video.seekTo(Duration.zero);
      await video.setVolume(0);
    }
    final snap = _audioPlayer.snapshot;
    if (snap.isPlaying || snap.isPaused) {
      await _audioPlayer.stop();
    }
    _finishingPair = false;
    if (mounted) setState(() {});
  }

  void _scheduleVideoResync() {
    _resyncTimer?.cancel();
    var checks = 0;
    _resyncTimer = Timer.periodic(const Duration(milliseconds: 220), (timer) {
      checks += 1;
      unawaited(_resyncVideoToAudio());
      if (checks >= 2) timer.cancel();
    });
  }

  Future<void> _resyncVideoToAudio() async {
    if (_holdingSync ||
        _finishingPair ||
        !_sharedEndArmed ||
        _phase != _DemoPhase.listen) {
      return;
    }
    final video = _syncedVideo;
    final snap = _audioPlayer.snapshot;
    if (video == null || (!snap.isPlaying && !snap.isPaused)) return;
    final delta = (video.value.position - snap.position).inMilliseconds.abs();
    if (delta > _syncDrift.inMilliseconds) {
      await video.seekTo(snap.position);
    }
  }

  Future<void> _prepareSyncedVideo(
    VideoPlayerController video, {
    bool seekToStart = false,
    bool play = true,
  }) async {
    await video.setVolume(0);
    await video.setLooping(false);
    if (seekToStart) {
      await video.seekTo(Duration.zero);
    }
    if (play) await video.play();
  }

  String? _assetFor(String option) =>
      option == 'A' ? _content.audioAssetA : _content.audioAssetB;

  bool _isPlaying(String option) {
    final asset = _assetFor(option);
    if (asset != null) return _audioPlayer.snapshot.isPlayingOption(option);
    return _mockPlayingOption == option && !_mockPaused;
  }

  bool _isPaused(String option) {
    final asset = _assetFor(option);
    if (asset != null) return _audioPlayer.snapshot.isPausedOption(option);
    return _mockPlayingOption == option && _mockPaused;
  }

  double _progressFor(String option) {
    final asset = _assetFor(option);
    if (asset != null) {
      final snap = _audioPlayer.snapshot;
      if (snap.isActive(option)) return snap.progress;
      return 0;
    }
    if (_mockPlayingOption == option) {
      return (_mockPositionMs / _mockDurationMs).clamp(0.0, 1.0);
    }
    return 0;
  }

  Future<void> _goToPhase(_DemoPhase phase) async {
    if (_phase == _DemoPhase.listen) {
      await _stopAllPlayback();
    }
    if (_phase == _DemoPhase.video) {
      await _pauseVideo();
    }
    await _fadeController.reverse();
    if (!mounted) return;
    setState(() {
      _phase = phase;
      if (phase == _DemoPhase.listen) {
        _selectedOption = null;
        _listenCounts.clear();
      }
    });
    if (phase == _DemoPhase.video) {
      await _initVideo();
    }
    if (phase == _DemoPhase.listen) {
      final video = _syncedVideo;
      if (video != null) await video.setVolume(0);
    }
    await _fadeController.forward();
  }

  Future<void> _stopAllPlayback() async {
    _mockPlaybackTimer?.cancel();
    _resyncTimer?.cancel();
    _sharedEndArmed = false;
    _holdingSync = false;
    _mockPlayingOption = null;
    _mockPaused = false;
    _mockPositionMs = 0;
    final video = _videoController;
    if (video != null && video.value.isInitialized && video.value.isPlaying) {
      await video.pause();
    }
    await _audioPlayer.stop();
  }

  Future<void> _playPauseOption(String option) async {
    if (!_canPlay(option)) return;
    final asset = _assetFor(option);
    try {
      if (asset != null) {
        final action = _canSyncVideo
            ? await _playPauseSynced(option, asset)
            : await _audioPlayer.playOption(option, asset);
        _noteListen(option, action);
        if (mounted) setState(() {});
        return;
      }
      _playPauseMock(option);
      if (mounted) setState(() {});
    } catch (error) {
      debugPrint('Audio: $error');
    }
  }

  void _playPauseMock(String option) {
    if (_mockPlayingOption == option && !_mockPaused) {
      _mockPlaybackTimer?.cancel();
      _mockPaused = true;
      return;
    }

    if (_mockPlayingOption == option && _mockPaused) {
      _mockPaused = false;
      _startMockPlayback(option);
      return;
    }

    _mockPlaybackTimer?.cancel();
    _mockPlayingOption = option;
    _mockPaused = false;
    _mockPositionMs = 0;
    _noteListen(option, ListenAction.started);
    _startMockPlayback(option);
  }

  Future<ListenAction> _playPauseSynced(String option, String asset) async {
    final video = _syncedVideo;
    if (video == null) {
      return _audioPlayer.playOption(option, asset);
    }

    final snap = _audioPlayer.snapshot;
    if (snap.isPlayingOption(option)) {
      final pausing = video.pause();
      final action = await _audioPlayer.playOption(option, asset);
      await pausing;
      return action;
    }

    final resume = snap.isPausedOption(option);
    _holdingSync = true;
    _sharedEndArmed = true;
    try {
      await _prepareSyncedVideo(video, seekToStart: !resume);
      return await _audioPlayer.playOption(option, asset);
    } finally {
      _holdingSync = false;
      _scheduleVideoResync();
    }
  }

  void _startMockPlayback(String option) {
    _mockPlaybackTimer?.cancel();
    _mockPlaybackTimer = Timer.periodic(const Duration(milliseconds: 50), (
      timer,
    ) {
      if (!mounted || _mockPlayingOption != option || _mockPaused) return;
      _mockPositionMs += 50;
      if (_mockPositionMs >= _mockDurationMs) {
        timer.cancel();
        setState(() {
          _mockPlayingOption = null;
          _mockPaused = false;
          _mockPositionMs = 0;
        });
        return;
      }
      setState(() {});
    });
  }

  /// Floats between the answer and the result.
  ProgressNotice? _notice;

  void _afterNotice() {
    if (!mounted) return;
    setState(() => _notice = null);
    _goToPhase(_DemoPhase.feedback);
  }

  /// The listener's progress, for the answer screen (EQ Inicial).
  String? _progressNote;

  Future<void> _selectOption(String option) async {
    // One answer per exercise, even with a double tap.
    if (_selectedOption != null) return;
    setState(() => _selectedOption = option);
    await _stopAllPlayback();
    if (!mounted) return;
    await MockSession.recordExerciseResult(
      exerciseId: _currentExerciseId,
      correct: option == _content.correctOption,
    );
    ProgressNotice? pending;
    if (widget.practice && _isEqCategory) {
      final outcome = await Practice.eqInitial.record(
        correct: option == _content.correctOption,
      );
      _progressNote = outcome.note;
      pending = outcome.notice;
    }
    Future.delayed(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      if (pending == null) {
        _goToPhase(_DemoPhase.feedback);
      } else {
        setState(() => _notice = pending);
      }
    });
  }

  String get _currentExerciseId {
    if (_isEqCategory) return _currentEqExercise().id;
    if (_isEscuchaRealCategory) {
      final index = _exerciseIndex.clamp(
        0,
        EscuchaRealExercises.exercises.length - 1,
      );
      return EscuchaRealExercises.exercises[index].id;
    }
    return switch (_category) {
      OnboardingOption.dinamicaCompresion => 'DYN_01',
      _ => '${_category.name}_$_exerciseIndex',
    };
  }

  bool get _isEqCategory =>
      _category == OnboardingOption.ecualizacionFrecuencias;

  bool get _isEscuchaRealCategory => _category == OnboardingOption.escuchaReal;

  bool get _isCorrectAnswer => _selectedOption == _content.correctOption;

  Exercise _currentEqExercise() {
    final exercises = ExerciseRepository.instance.byModule(
      OnboardingOption.ecualizacionFrecuencias.name,
    );
    if (exercises.isEmpty) {
      throw StateError('No hay ejercicios de ecualización cargados.');
    }
    final index = _exerciseIndex.clamp(0, exercises.length - 1);
    return exercises[index];
  }

  CategoryDemoContent _buildContentForCurrentExercise() {
    if (_isEqCategory) {
      return ExerciseDemoMapper.toContent(
        _currentEqExercise(),
        random: _random,
      );
    }
    if (_isEscuchaRealCategory) {
      final index = _exerciseIndex.clamp(
        0,
        EscuchaRealExercises.exercises.length - 1,
      );
      return EscuchaRealExercises.toDemoContent(
        EscuchaRealExercises.exercises[index],
        random: _random,
      );
    }
    return CategoryDemoContent.forCategory(_category);
  }

  Future<void> _showAnswerReveal() async {
    await _goToPhase(_DemoPhase.reveal);
  }

  Future<void> _nextPractice() async {
    await _stopAllPlayback();
    if (!mounted) return;
    // Registered at the limit: the gate already went home. "Ahora no":
    // stay on the result.
    if (!await ensureCanPractice(context) || !mounted) return;
    // The one chosen ahead (its sounds are already downloading).
    final next =
        _upcomingIndex ??
        EqInitialPractice.pickIndex(avoidId: _currentExerciseId);
    if (next == null) {
      Navigator.maybePop(context);
      return;
    }
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.demo,
      arguments: DemoExperienceArgs(
        category: _category,
        exerciseIndex: next,
        practice: true,
      ),
    );
  }

  Future<void> _enterLightHome() async {
    await MockSession.completeDemo();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.home, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return CinematicScreen(
      child: Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(
            opacity: _fade,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                children: [
                  CinematicNavBar(
                    backLabel: 'Back',
                    onBack: _phase == _DemoPhase.intro
                        ? null
                        : () {
                            switch (_phase) {
                              case _DemoPhase.video:
                                _goToPhase(_DemoPhase.intro);
                              case _DemoPhase.listen:
                                if (widget.practice) {
                                  Navigator.maybePop(context);
                                } else {
                                  _goToPhase(
                                    _hasVideo
                                        ? _DemoPhase.video
                                        : _DemoPhase.intro,
                                  );
                                }
                              case _DemoPhase.feedback:
                                Navigator.maybePop(context);
                              case _DemoPhase.reveal:
                                _goToPhase(_DemoPhase.feedback);
                              case _DemoPhase.intro:
                                Navigator.maybePop(context);
                            }
                          },
                  ),
                  if (_isEqCategory) ...[
                    const TrainingContextLink(contextId: TrainingContextIds.eq),
                    const SizedBox(height: 8),
                  ],
                  Expanded(child: _buildPhaseContent()),
                  _buildBottomAction(),
                ],
              ),
            ),
          ),
          if (_notice case final notice?)
            FloatingNotice(notice: notice, onDone: _afterNotice),
        ],
      ),
    );
  }

  Future<void> _selectOrbOption(String option) async {
    if (option == _orbOption) return;
    if (_isPlaying(option) || _isPaused(_orbOption) || _isPlaying(_orbOption)) {
      await _stopAllPlayback();
    }
    if (mounted) setState(() => _orbOption = option);
  }

  Widget _listenStack() {
    final scene = _hasVideo ? _videoController : null;
    final option = _content.singleListen ? 'A' : _orbOption;
    final snap = _audioPlayer.snapshot;
    final real = _assetFor(option) != null && snap.isActive(option);

    return Column(
      children: [
        if (scene != null) ...[
          _SceneVideoFrame(controller: scene, accent: _category.accent),
          const SizedBox(height: 20),
        ],
        OrbPlayer(
          sources: _content.singleListen
              ? const [
                  OrbSource(id: 'A', tab: 'A', title: 'Escucha el fragmento'),
                ]
              : const [
                  OrbSource(id: 'A', tab: 'A', title: 'Versión A'),
                  OrbSource(id: 'B', tab: 'B', title: 'Versión B'),
                ],
          selectedId: option,
          onSelect: (id) => unawaited(_selectOrbOption(id)),
          isPlaying: _isPlaying(option),
          isPaused: _isPaused(option),
          progress: _progressFor(option),
          position: real ? snap.position : null,
          duration: real ? snap.duration : null,
          listensUsed: _listensUnlimited ? null : (_listenCounts[option] ?? 0),
          enabled: _canPlay(option),
          onPlayPause: () => unawaited(_playPauseOption(option)),
        ),
      ],
    );
  }

  Widget _buildPhaseContent() {
    return switch (_phase) {
      _DemoPhase.intro => _IntroPhase(
        pulse: _pulse,
        category: _category,
        content: _content,
      ),
      _DemoPhase.video => _VideoPhase(
        content: _content,
        accent: _category.accent,
        controller: _videoController,
      ),
      _DemoPhase.listen => _ListenPhase(
        pulse: _pulse,
        content: _content,
        player: _listenStack(),
        onSelect: _selectOption,
      ),
      _DemoPhase.feedback => _FeedbackPhase(
        pulse: _pulse,
        content: _content,
        isCorrect: _isCorrectAnswer,
        chosen: 'Versión ${_selectedOption ?? ''}',
        note: _progressNote,
        player: _listenStack(),
      ),
      _DemoPhase.reveal => _AnswerRevealPhase(
        pulse: _pulse,
        content: _content,
        accent: _category.accent,
        player: _listenStack(),
      ),
    };
  }

  Widget _buildBottomAction() {
    return switch (_phase) {
      _DemoPhase.intro => SizedBox(
        width: double.infinity,
        child: GradientButton(
          label: _hasVideo ? 'VER ESCENA' : 'ESCUCHAR',
          icon: Icons.play_arrow_rounded,
          emphasized: true,
          onPressed: () =>
              _goToPhase(_hasVideo ? _DemoPhase.video : _DemoPhase.listen),
        ),
      ),
      _DemoPhase.video => SizedBox(
        width: double.infinity,
        child: GradientButton(
          label: 'ESCUCHAR',
          icon: Icons.play_arrow_rounded,
          emphasized: true,
          onPressed: () => _goToPhase(_DemoPhase.listen),
        ),
      ),
      _DemoPhase.listen => const SizedBox(height: 50),
      _DemoPhase.feedback => _buildFeedbackActions(),
      _DemoPhase.reveal => _buildRevealActions(),
    };
  }

  Widget get _continueButton => widget.practice
      ? GradientButton(
          label: 'SIGUIENTE EJERCICIO',
          onPressed: () => unawaited(_nextPractice()),
        )
      : GradientButton(label: 'EXPLORAR APP', onPressed: _enterLightHome);

  /// No retry loop: a wrong answer moves on like a right one, with the
  /// answer available only if the listener asks for it.
  Widget _buildFeedbackActions() {
    if (_isCorrectAnswer) {
      return SizedBox(width: double.infinity, child: _continueButton);
    }

    return Column(
      children: [
        SizedBox(width: double.infinity, child: _continueButton),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: GradientButton(
            label: 'VER RESPUESTA',
            compact: true,
            translucent: true,
            onPressed: _showAnswerReveal,
          ),
        ),
      ],
    );
  }

  Widget _buildRevealActions() {
    return SizedBox(width: double.infinity, child: _continueButton);
  }
}

class _VideoPhase extends StatelessWidget {
  const _VideoPhase({
    required this.content,
    required this.accent,
    required this.controller,
  });

  final CategoryDemoContent content;
  final Color accent;
  final VideoPlayerController? controller;

  @override
  Widget build(BuildContext context) {
    final isReady = controller != null && controller!.value.isInitialized;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ExerciseFocusHeader(
          instruction: content.introTitle,
          question: content.question,
          hint: 'Observa la escena antes de escuchar las opciones.',
          questionSize: 24,
        ),
        const SizedBox(height: 24),
        AspectRatio(
          aspectRatio: isReady ? controller!.value.aspectRatio : 16 / 9,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.14),
                  blurRadius: 24,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: isReady
                  ? VideoPlayer(controller!)
                  : Center(
                      child: CircularProgressIndicator(
                        color: accent.withValues(alpha: 0.8),
                        strokeWidth: 2,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IntroPhase extends StatelessWidget {
  const _IntroPhase({
    required this.pulse,
    required this.category,
    required this.content,
  });

  final Animation<double> pulse;
  final OnboardingOption category;
  final CategoryDemoContent content;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ScaleTransition(
          scale: pulse,
          child: ModuleNeonIcon(
            type: category.iconType,
            accentStart: category.accent,
            accentEnd: category.accent,
            isActive: true,
            size: 88,
          ),
        ),
        const SizedBox(height: 28),
        Text(
          category.title,
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(color: category.accent),
        ),
        const SizedBox(height: 20),
        ExerciseFocusHeader(
          instruction: content.introTitle,
          question: content.question,
          hint: content.introSubtitle,
          questionSize: 26,
        ),
      ],
    );
  }
}

class _ListenPhase extends StatelessWidget {
  const _ListenPhase({
    required this.pulse,
    required this.content,
    required this.player,
    required this.onSelect,
  });

  final Animation<double> pulse;
  final CategoryDemoContent content;
  final Widget player;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      ExerciseFocusHeader(
        instruction: content.introTitle,
        question: content.question,
        hint: content.listenHint,
        questionSize: 24,
      ),
      const SizedBox(height: 28),
      player,
      const SizedBox(height: 28),
      Text('Tu respuesta', style: AppTypography.exerciseInstruction),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: OptionChoiceCard(
              slot: OptionSlot.a,
              label: content.choiceA,
              selected: false,
              pulse: pulse,
              showWaveform: true,
              onTap: () => onSelect('A'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OptionChoiceCard(
              slot: OptionSlot.b,
              label: content.choiceB,
              selected: false,
              pulse: pulse,
              showWaveform: true,
              onTap: () => onSelect('B'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Text(
        'Tómate tu tiempo antes de responder.',
        textAlign: TextAlign.center,
        style: AppTypography.exerciseHint,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: children,
            ),
          ),
        );
      },
    );
  }
}

class _SceneVideoFrame extends StatelessWidget {
  const _SceneVideoFrame({required this.controller, required this.accent});

  final VideoPlayerController controller;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final ready = controller.value.isInitialized;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.14),
            blurRadius: 24,
            spreadRadius: -4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: AspectRatio(
          aspectRatio: ready && controller.value.aspectRatio > 0
              ? controller.value.aspectRatio
              : 16 / 9,
          child: ready
              ? VideoPlayer(controller)
              : Center(
                  child: CircularProgressIndicator(
                    color: accent.withValues(alpha: 0.8),
                    strokeWidth: 2,
                  ),
                ),
        ),
      ),
    );
  }
}

class _FeedbackPhase extends StatelessWidget {
  const _FeedbackPhase({
    required this.pulse,
    required this.content,
    required this.isCorrect,
    required this.chosen,
    this.note,
    required this.player,
  });

  final Animation<double> pulse;
  final CategoryDemoContent content;
  final bool isCorrect;

  /// What the listener chose.
  final String chosen;
  final String? note;
  final Widget player;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        Center(
          child: ScaleTransition(
            scale: pulse,
            child: ResultIcon(isCorrect: isCorrect),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          isCorrect ? content.feedbackTitle : 'No acertaste esta vez.',
          textAlign: TextAlign.center,
          style: AppTypography.display(26),
        ),
        const SizedBox(height: 16),
        // The right version stays behind VER RESPUESTA.
        AnswerSummary(chosen: chosen, isCorrect: isCorrect),
        const SizedBox(height: 16),
        Text(
          isCorrect ? content.feedbackBody : content.feedbackIncorrectBody,
          textAlign: TextAlign.center,
          style: AppTypography.tagline(
            15,
          ).copyWith(color: AppColors.textSecondary),
        ),
        if (note case final text?) ...[
          const SizedBox(height: 16),
          ProgressNote(text),
        ],
        const SizedBox(height: 28),
        player,
      ],
    );
  }
}

class _AnswerRevealPhase extends StatelessWidget {
  const _AnswerRevealPhase({
    required this.pulse,
    required this.content,
    required this.accent,
    required this.player,
  });

  final Animation<double> pulse;
  final CategoryDemoContent content;
  final Color accent;
  final Widget player;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        Center(
          child: ScaleTransition(
            scale: pulse,
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.12),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.2),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: Icon(
                Icons.lightbulb_outline_rounded,
                size: 34,
                color: accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'Tómate un momento para comparar nuevamente.',
          textAlign: TextAlign.center,
          style: AppTypography.display(24),
        ),
        const SizedBox(height: 20),
        Text(
          'La respuesta correcta era ${content.correctChoiceLabel}.',
          textAlign: TextAlign.center,
          style: AppTypography.cardTitle.copyWith(color: AppColors.right),
        ),
        const SizedBox(height: 12),
        Text(
          content.feedbackBody,
          textAlign: TextAlign.center,
          style: AppTypography.tagline(
            15,
          ).copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 28),
        player,
      ],
    );
  }
}
