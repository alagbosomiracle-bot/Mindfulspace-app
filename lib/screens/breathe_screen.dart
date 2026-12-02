import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

class BreatheScreen extends StatefulWidget {
  @visibleForTesting
  final Duration Function()? elapsedTimeOverride;

  const BreatheScreen({
    super.key,
    this.elapsedTimeOverride,
  });

  @override
  State<BreatheScreen> createState() => _BreatheScreenState();
}

class _BreatheScreenState extends State<BreatheScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _inhaleDuration = Duration(seconds: 4);
  static const _exhaleDuration = Duration(seconds: 6);
  static const _cycleDuration = Duration(seconds: 10);

  late final AnimationController _breathingAnimation;
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _sessionTimer;

  int _selectedMinutes = 1;
  int _remainingSeconds = 60;
  int _phaseRemainingSeconds = 4;
  bool _isRunning = false;
  bool _isPaused = false;
  bool _isInhaling = true;
  bool _isComplete = false;
  bool _reducedMotion = false;
  Duration _sessionDuration = const Duration(minutes: 1);
  Duration _phaseElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _breathingAnimation = AnimationController(
      vsync: this,
      duration: _inhaleDuration,
    );
    _breathingAnimation.value = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion == _reducedMotion) return;

    _reducedMotion = reducedMotion;
    if (_isRunning) {
      _breathingAnimation.stop();
      _breathingAnimation.value = _reducedMotion
          ? (_isInhaling ? 1 : 0)
          : _phaseProgressValue;
      if (!_reducedMotion) _continuePhaseAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _pauseSession();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionTimer?.cancel();
    _stopwatch.stop();
    _breathingAnimation.dispose();
    super.dispose();
  }

  Duration get _elapsed =>
      widget.elapsedTimeOverride?.call() ?? _stopwatch.elapsed;

  double get _phaseProgressValue {
    final phaseLength =
        _isInhaling ? _inhaleDuration.inMilliseconds : _exhaleDuration.inMilliseconds;
    final progress = (_phaseElapsed.inMilliseconds / phaseLength)
        .clamp(0.0, 1.0);
    return _isInhaling ? progress : 1 - progress;
  }

  void _selectDuration(int minutes) {
    if (_isRunning) return;
    setState(() {
      _selectedMinutes = minutes;
      _remainingSeconds = minutes * 60;
      _isComplete = false;
    });
  }

  void _startSession() {
    if (_isRunning || _selectedMinutes <= 0) return;

    _sessionTimer?.cancel();
    _stopwatch
      ..reset()
      ..start();
    _sessionDuration = Duration(minutes: _selectedMinutes);
    _phaseElapsed = Duration.zero;

    setState(() {
      _isRunning = true;
      _isPaused = false;
      _isComplete = false;
      _isInhaling = true;
      _remainingSeconds = _sessionDuration.inSeconds;
      _phaseRemainingSeconds = _inhaleDuration.inSeconds;
    });

    _breathingAnimation
      ..stop()
      ..duration = _inhaleDuration
      ..value = _reducedMotion ? 1 : 0;
    if (!_reducedMotion) _breathingAnimation.forward();

    _sessionTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _updateSession(),
    );
  }

  void _updateSession() {
    if (!mounted || !_isRunning || _isPaused) return;

    final elapsed = _elapsed;
    final remaining = _sessionDuration - elapsed;
    if (remaining <= Duration.zero) {
      _completeSession();
      return;
    }

    final cyclePosition =
        elapsed.inMilliseconds % _cycleDuration.inMilliseconds;
    final shouldInhale = cyclePosition < _inhaleDuration.inMilliseconds;
    final phaseStart = shouldInhale
        ? Duration.zero
        : _inhaleDuration;
    final phaseElapsed = Duration(
      milliseconds: cyclePosition - phaseStart.inMilliseconds,
    );
    final phaseDuration = shouldInhale ? _inhaleDuration : _exhaleDuration;
    final phaseRemaining = phaseDuration - phaseElapsed;

    if (shouldInhale != _isInhaling) {
      _setBreathingPhase(
        inhale: shouldInhale,
        elapsed: phaseElapsed,
        duration: phaseDuration,
      );
    } else {
      _phaseElapsed = phaseElapsed;
    }

    setState(() {
      _remainingSeconds = (remaining.inMilliseconds / 1000).ceil();
      _phaseRemainingSeconds =
          (phaseRemaining.inMilliseconds / 1000).ceil().clamp(0, 10);
    });
  }

  void _setBreathingPhase({
    required bool inhale,
    required Duration elapsed,
    required Duration duration,
  }) {
    _isInhaling = inhale;
    _phaseElapsed = elapsed;
    _breathingAnimation
      ..stop()
      ..duration = duration;

    final progress = (elapsed.inMilliseconds / duration.inMilliseconds)
        .clamp(0.0, 1.0);
    _breathingAnimation.value = _reducedMotion
        ? (inhale ? 1 : 0)
        : inhale
            ? progress
            : 1 - progress;
    if (!_reducedMotion) _continuePhaseAnimation();
  }

  void _continuePhaseAnimation() {
    if (_isInhaling) {
      _breathingAnimation.forward();
    } else {
      _breathingAnimation.reverse();
    }
  }

  void _pauseSession() {
    if (!_isRunning || _isPaused) return;
    _sessionTimer?.cancel();
    _stopwatch.stop();
    _breathingAnimation.stop();
    setState(() {
      _isPaused = true;
    });
  }

  void _resumeSession() {
    if (!_isRunning || !_isPaused) return;
    _stopwatch.start();
    setState(() {
      _isPaused = false;
    });
    if (!_reducedMotion) _continuePhaseAnimation();
    _sessionTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _updateSession(),
    );
  }

  void _stopSession() {
    _sessionTimer?.cancel();
    _stopwatch
      ..stop()
      ..reset();
    _breathingAnimation
      ..stop()
      ..value = 0
      ..duration = _inhaleDuration;

    setState(() {
      _isRunning = false;
      _isPaused = false;
      _isComplete = false;
      _isInhaling = true;
      _phaseElapsed = Duration.zero;
      _phaseRemainingSeconds = _inhaleDuration.inSeconds;
      _remainingSeconds = _selectedMinutes * 60;
    });
  }

  void _completeSession() {
    if (!_isRunning) return;
    _sessionTimer?.cancel();
    _stopwatch
      ..stop()
      ..reset();
    _breathingAnimation
      ..stop()
      ..value = 0
      ..duration = _inhaleDuration;

    setState(() {
      _isRunning = false;
      _isPaused = false;
      _isComplete = true;
      _isInhaling = true;
      _phaseElapsed = Duration.zero;
      _phaseRemainingSeconds = _inhaleDuration.inSeconds;
      _remainingSeconds = 0;
    });
  }

  String get _instruction {
    if (_isComplete) return 'Session complete';
    if (_isPaused) return 'Paused — resume whenever you feel ready';
    return _isInhaling ? 'Breathe in gently' : 'Breathe out slowly';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final circleColors = isDark
        ? const [Color(0xFF786B9F), Color(0xFF477F79)]
        : const [Color(0xFF9D9FE8), Color(0xFF79C9BD)];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Guided breathing'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'A gentle moment for yourself',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: Space.sm),
              Text(
                'Follow a comfortable rhythm, or breathe naturally whenever you prefer.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Space.xl),
              SizedBox(
                height: 260,
                child: Center(
                  child: AnimatedBuilder(
                    animation: _breathingAnimation,
                    builder: (context, child) {
                      final diameter =
                          150 + (60 * _breathingAnimation.value);
                      return Semantics(
                        label: _instruction,
                        value: _isRunning
                            ? '$_phaseRemainingSeconds seconds remaining in phase'
                            : null,
                        child: Container(
                          width: diameter + 24,
                          height: diameter + 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: colors.primary.withValues(
                                  alpha: isDark ? 0.18 : 0.12,
                                ),
                                blurRadius: 28,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Container(
                              width: diameter,
                              height: diameter,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: circleColors,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Center(
                                child: Icon(
                                  Icons.spa_rounded,
                                  size: 44,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: Space.md),
              Text(
                _instruction,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: Space.sm),
              Text(
                _isRunning && !_isPaused
                    ? '$_phaseRemainingSeconds seconds'
                    : _isComplete
                        ? 'You can continue at your own pace.'
                        : _isPaused
                            ? 'Take all the time you need.'
                            : 'Inhale for 4 seconds • Exhale for 6 seconds',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Space.xl),
              Text(
                'Choose a session',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: Space.sm),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: Space.sm,
                children: [
                  _durationChip(1, colors, theme),
                  _durationChip(3, colors, theme),
                ],
              ),
              const SizedBox(height: Space.md),
              Text(
                _isRunning || _isComplete
                    ? _isComplete
                        ? 'Finished'
                        : '${_remainingSeconds ~/ 60}:${(_remainingSeconds % 60).toString().padLeft(2, '0')} remaining'
                    : 'You can stop or return to natural breathing at any time.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Space.lg),
              _buildControls(),
              const SizedBox(height: Space.md),
              Text(
                'If this feels uncomfortable, stop and breathe naturally.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _durationChip(int minutes, ColorScheme colors, ThemeData theme) {
    return ChoiceChip(
      label: Text('$minutes minute${minutes == 1 ? '' : 's'}'),
      selected: _selectedMinutes == minutes,
      onSelected: _isRunning ? null : (_) => _selectDuration(minutes),
      selectedColor: colors.primaryContainer,
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: _selectedMinutes == minutes
            ? colors.onPrimaryContainer
            : colors.onSurface,
      ),
    );
  }

  Widget _buildControls() {
    if (_isComplete) {
      return FilledButton.icon(
        onPressed: _startSession,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Begin again'),
      );
    }
    if (!_isRunning) {
      return FilledButton.icon(
        onPressed: _startSession,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Begin exercise'),
      );
    }

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _isPaused ? _resumeSession : _pauseSession,
            icon: Icon(
              _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            ),
            label: Text(_isPaused ? 'Resume' : 'Pause'),
          ),
        ),
        const SizedBox(width: Space.sm),
        OutlinedButton.icon(
          onPressed: _stopSession,
          icon: const Icon(Icons.stop_rounded),
          label: const Text('Stop'),
        ),
      ],
    );
  }
}
