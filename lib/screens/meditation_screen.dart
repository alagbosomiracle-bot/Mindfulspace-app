
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../services/meditation_service.dart';
import '../widgets/breathing_circle.dart';
import '../widgets/meditation_header.dart';
import '../widgets/meditation_timer.dart';
import '../widgets/sound_card.dart';
import 'meditation_history_screen.dart';

class MeditationScreen extends StatefulWidget {
  final String? userId;
  final MeditationService? meditationService;

  const MeditationScreen({
    super.key,
    this.userId,
    this.meditationService,
  });

  @override
  State<MeditationScreen> createState() => _MeditationScreenState();
}

class _MeditationScreenState extends State<MeditationScreen>
    with WidgetsBindingObserver {
  late MeditationService _meditationService;
  final AudioPlayer player = AudioPlayer();

  Timer? timer;
  DateTime? targetEndTime;

  int selectedMinutes = 5;
  int remainingSeconds = 300;

  bool isRunning = false;
  bool isPaused = false;

  String? currentSound;
  double volume = 1.0;
  int _audioOperation = 0;

  int totalMinutes = 0;
  int totalSessions = 0;
  bool isLoadingProgress = true;
  bool progressLoadError = false;
  bool isSavingSession = false;
  bool sessionSaved = false;
  bool completedSessionPending = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _meditationService =
        widget.meditationService ??
        MeditationService(userId: widget.userId);
    loadMeditationProgress();
  }

  @override
  void didUpdateWidget(covariant MeditationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(
          oldWidget.meditationService,
          widget.meditationService,
        )) {
      timer?.cancel();
      _loadGeneration++;
      setState(() {
        isRunning = false;
        isPaused = false;
        remainingSeconds = selectedMinutes * 60;
        totalMinutes = 0;
        totalSessions = 0;
        isLoadingProgress = true;
        progressLoadError = false;
        sessionSaved = false;
        completedSessionPending = false;
      });
      _meditationService =
          widget.meditationService ??
          MeditationService(userId: widget.userId);
      player.stop();
      loadMeditationProgress();
    }
  }

  Future<void> loadMeditationProgress() async {
    final generation = ++_loadGeneration;
    final userId = widget.userId ?? _meditationService.activeUserId;

    setState(() {
      isLoadingProgress = true;
      progressLoadError = false;
    });

    try {
      final history = await _meditationService.getMeditationHistory();

      int minutes = 0;

      for (final session in history) {
        minutes += (session['minutes'] as num).toInt();
      }

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_meditationService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        totalMinutes = minutes;
        totalSessions = history.length;
        isLoadingProgress = false;
        progressLoadError = false;
      });
    } catch (error) {
      debugPrint('Meditation progress load failed (${error.runtimeType}).');

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_meditationService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        isLoadingProgress = false;
        progressLoadError = true;
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    _audioOperation++;
    WidgetsBinding.instance.removeObserver(this);
    player.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (isRunning && !isPaused) {
        _captureRemainingAndPause();
      }
      player.stop();
      return;
    }

    if (state == AppLifecycleState.resumed && isRunning && isPaused) {
      setState(() {});
    }
  }

  Future<void> playSound(String fileName) async {
    final operation = ++_audioOperation;
    try {
      if (currentSound == fileName) {
        await player.stop();

        if (!mounted || operation != _audioOperation) return;

        setState(() {
          currentSound = null;
        });

        return;
      }

      await player.stop();
      await player.setVolume(volume);

      await player.play(AssetSource('sounds/$fileName'));

      if (!mounted || operation != _audioOperation) return;

      setState(() {
        currentSound = fileName;
      });
    } catch (error) {
      if (!mounted || operation != _audioOperation) return;
      debugPrint('Ambient audio playback failed (${error.runtimeType}).');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to play this sound. Try again.')),
      );
    }
  }

  Future<void> _completeMeditation() async {
    if (!isRunning && remainingSeconds != 0) return;
    if (completedSessionPending && isSavingSession) return;

    timer?.cancel();
    targetEndTime = null;
    await player.stop();

    if (!mounted) return;

    setState(() {
      isRunning = false;
      isPaused = false;
      currentSound = null;
      remainingSeconds = 0;
      completedSessionPending = true;
      sessionSaved = false;
    });

    await _saveCompletedSession();
  }

  Future<void> _saveCompletedSession() async {
    if (isSavingSession || sessionSaved || !completedSessionPending) return;
    if (!mounted) return;

    final userId = widget.userId ?? _meditationService.activeUserId;
    setState(() {
      isSavingSession = true;
    });

    try {
      await _meditationService.saveSession(selectedMinutes);

      if (!mounted ||
          userId != (_meditationService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        sessionSaved = true;
        completedSessionPending = false;
        isSavingSession = false;
      });
      await loadMeditationProgress();
    } catch (error) {
      debugPrint('Meditation session save failed (${error.runtimeType}).');
      if (!mounted ||
          userId != (_meditationService.activeUserId ?? userId)) {
        return;
      }
      setState(() {
        isSavingSession = false;
      });
    }

    if (!mounted) return;
    await _showCompletionDialog();
  }

  Future<void> _showCompletionDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Session Complete 🌿'),
        content: Text(
          sessionSaved
              ? 'You completed a $selectedMinutes-minute meditation.\n\n'
                    'You took a moment for yourself today.\n\n'
                    'Be proud of that.'
              : 'Your meditation ended, but we couldn’t save it to your history. '
                    'Your progress was not recorded. Retry when your connection is available.',
        ),
        actions: [
          if (!sessionSaved)
            TextButton(
              onPressed: isSavingSession
                  ? null
                  : () async {
                      Navigator.pop(dialogContext);
                      await _saveCompletedSession();
                    },
              child: const Text('Retry save'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(sessionSaved ? 'Thank You' : 'Close'),
          ),
        ],
      ),
    );
  }

  void startMeditation() {
    if (isRunning) return;
    timer?.cancel();
    targetEndTime =
        DateTime.now().add(Duration(seconds: remainingSeconds));

    setState(() {
      isRunning = true;
      isPaused = false;

      if (remainingSeconds <= 0) {
        remainingSeconds = selectedMinutes * 60;
      }
    });

    _startTimer();
  }

  void pauseMeditation() {
    if (!isRunning) return;
    _captureRemainingAndPause();
  }

  void _captureRemainingAndPause() {
    timer?.cancel();
    if (targetEndTime != null) {
      final remaining = targetEndTime!
          .difference(DateTime.now())
          .inMilliseconds;
      remainingSeconds = remaining <= 0
          ? 0
          : (remaining / 1000).ceil();
    }
    targetEndTime = null;

    if (mounted) {
      setState(() {
        isPaused = true;
      });
    } else {
      isPaused = true;
    }
  }

  void resumeMeditation() {
    if (!isRunning || !isPaused) return;

    timer?.cancel();
    targetEndTime =
        DateTime.now().add(Duration(seconds: remainingSeconds));

    setState(() {
      isPaused = false;
    });

    _startTimer();
  }

  void _startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted || isPaused || targetEndTime == null) return;

      final milliseconds =
          targetEndTime!.difference(DateTime.now()).inMilliseconds;
      final nextRemaining = milliseconds <= 0
          ? 0
          : (milliseconds / 1000).ceil();

      if (nextRemaining == remainingSeconds) return;

      setState(() {
        remainingSeconds = nextRemaining;
      });

      if (nextRemaining <= 0) {
        timer?.cancel();
        _completeMeditation();
      }
    });
  }

  Future<void> stopMeditation() async {
    timer?.cancel();
    targetEndTime = null;
    await player.stop();

    if (!mounted) return;

    setState(() {
      isRunning = false;
      isPaused = false;
      currentSound = null;
      remainingSeconds = selectedMinutes * 60;
      completedSessionPending = false;
      sessionSaved = false;
    });
  }

  String formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');

    return '$mins:$secs';
  }

  Widget minuteChip(int minute) {
    final selected = selectedMinutes == minute;

    return ChoiceChip(
      label: Text('$minute min'),
      selected: selected,
      onSelected: (_) {
        if (isRunning) return;

        setState(() {
          selectedMinutes = minute;
          remainingSeconds = minute * 60;
        });
      },
    );
  }

  Widget buildControlButton() {
    if (!isRunning) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: startMeditation,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Begin Meditation'),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: isPaused ? resumeMeditation : pauseMeditation,
            icon: Icon(
              isPaused
                  ? Icons.play_arrow_rounded
                  : Icons.pause_rounded,
            ),
            label: Text(isPaused ? 'Resume' : 'Pause'),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          height: 56,
          width: 56,
          child: OutlinedButton(
            onPressed: stopMeditation,
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Icon(Icons.stop_rounded),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final focusGradient = isDark
        ? const [
            Color(0xFF35313F),
            Color(0xFF293A35),
          ]
        : const [
            Color(0xFFEDE7F6),
            Color(0xFFE8F5F2),
          ];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Meditation'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: colors.onSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MeditationHeader(),

              const SizedBox(height: 8),

              // Meditation focus area
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: LinearGradient(
                    colors: focusGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  children: [
                    const BreathingCircle(),

                    const SizedBox(height: 18),

                    MeditationTimer(
                      time: formatTime(remainingSeconds),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      isPaused
                          ? 'Paused'
                          : isRunning
                              ? 'Stay present'
                              : 'Find your stillness',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 22),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        minuteChip(2),
                        minuteChip(5),
                        minuteChip(10),
                        minuteChip(15),
                      ],
                    ),

                    const SizedBox(height: 22),

                    buildControlButton(),

                    if (completedSessionPending) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: isSavingSession
                            ? null
                            : _saveCompletedSession,
                        icon: isSavingSession
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.cloud_upload_outlined),
                        label: Text(
                          isSavingSession
                              ? 'Saving session...'
                              : 'Retry saving meditation',
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // Ambient sounds
              Text(
                'Your atmosphere',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Choose a sound to accompany your meditation.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 16),

              SoundCard(
                icon: Icons.water_drop_rounded,
                title: currentSound == 'rain.mp3'
                    ? 'Gentle Rain • Playing'
                    : 'Gentle Rain',
                subtitle: 'Soft rainfall for relaxation',
                onTap: () => playSound('rain.mp3'),
              ),

              const SizedBox(height: 12),

              SoundCard(
                icon: Icons.waves_rounded,
                title: currentSound == 'ocean.mp3'
                    ? 'Ocean Waves • Playing'
                    : 'Ocean Waves',
                subtitle: 'Peaceful shoreline ambience',
                onTap: () => playSound('ocean.mp3'),
              ),

              const SizedBox(height: 12),

              SoundCard(
                icon: Icons.park_rounded,
                title: currentSound == 'forest.mp3'
                    ? 'Forest Breeze • Playing'
                    : 'Forest Breeze',
                subtitle: 'Birds, leaves and fresh air',
                onTap: () => playSound('forest.mp3'),
              ),

              const SizedBox(height: 12),

              SoundCard(
                icon: Icons.local_fire_department_rounded,
                title: currentSound == 'fireplace.mp3'
                    ? 'Fireplace • Playing'
                    : 'Fireplace',
                subtitle: 'Warm and cozy ambience',
                onTap: () => playSound('fireplace.mp3'),
              ),

              const SizedBox(height: 20),

              // Volume control
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      volume == 0
                          ? Icons.volume_off_rounded
                          : Icons.volume_down_rounded,
                      color: colors.primary,
                    ),
                    Expanded(
                      child: Slider(
                        value: volume,
                        min: 0,
                        max: 1,
                        divisions: 10,
                        onChanged: (value) {
                          setState(() {
                            volume = value;
                          });

                          player.setVolume(value);
                        },
                      ),
                    ),
                    Icon(
                      Icons.volume_up_rounded,
                      color: colors.primary,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Meditation progress
              if (isLoadingProgress)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (progressLoadError)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_off_outlined,
                        color: colors.error,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "We couldn't load your meditation progress.",
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: loadMeditationProgress,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Your meditation journey',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      Row(
                        children: [
                          Expanded(
                            child: _ProgressStat(
                              value: '$totalSessions',
                              label: 'Sessions',
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 42,
                            color: colors.outlineVariant,
                          ),
                          Expanded(
                            child: _ProgressStat(
                              value: '$totalMinutes',
                              label: 'Minutes',
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      TextButton.icon(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                        MeditationHistoryScreen(
                                          userId: widget.userId,
                                          meditationService: _meditationService,
                                        ),
                            ),
                          );

                          if (!mounted) return;

                          await loadMeditationProgress();
                        },
                        icon: const Icon(Icons.history_rounded),
                        label: const Text('View Meditation History'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressStat extends StatelessWidget {
  final String value;
  final String label;

  const _ProgressStat({
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
