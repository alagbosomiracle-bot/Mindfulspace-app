import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';

class QuietCornerScreen extends StatefulWidget {
  const QuietCornerScreen({
    super.key,
    this.audioPlayer,
    this.soundPlayOverride,
    this.soundStopOverride,
  });

  final AudioPlayer? audioPlayer;
  final Future<void> Function(String asset)? soundPlayOverride;
  final Future<void> Function()? soundStopOverride;

  @override
  State<QuietCornerScreen> createState() => _QuietCornerScreenState();
}

class _QuietCornerScreenState extends State<QuietCornerScreen>
    with WidgetsBindingObserver {
  static const _sounds = [
    _QuietSound(
      title: 'Gentle rain',
      subtitle: 'Soft rainfall',
      asset: 'rain.mp3',
      icon: Icons.water_drop_rounded,
    ),
    _QuietSound(
      title: 'Ocean waves',
      subtitle: 'A peaceful shoreline',
      asset: 'ocean.mp3',
      icon: Icons.waves_rounded,
    ),
    _QuietSound(
      title: 'Forest breeze',
      subtitle: 'Leaves and distant birds',
      asset: 'forest.mp3',
      icon: Icons.park_rounded,
    ),
    _QuietSound(
      title: 'Fireplace',
      subtitle: 'A warm, quiet crackle',
      asset: 'fireplace.mp3',
      icon: Icons.local_fire_department_rounded,
    ),
  ];

  late final AudioPlayer _player;
  late final bool _ownsPlayer;
  String? _currentAsset;
  int _operation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsPlayer = widget.audioPlayer == null;
    _player = widget.audioPlayer ?? AudioPlayer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _stopAudio();
    }
  }

  @override
  void dispose() {
    _operation++;
    WidgetsBinding.instance.removeObserver(this);
    _stopAudio(updateState: false);
    if (_ownsPlayer) _player.dispose();
    super.dispose();
  }

  Future<void> _stopAudio({bool updateState = true}) async {
    _operation++;
    try {
      if (widget.soundStopOverride != null) {
        await widget.soundStopOverride!();
      } else {
        await _player.stop();
      }
    } on Exception catch (error) {
      debugPrint('Quiet Corner audio stop failed (${error.runtimeType}).');
    }
    if (!mounted || !updateState) return;
    setState(() {
      _currentAsset = null;
    });
  }

  Future<void> _toggleSound(_QuietSound sound) async {
    final operation = ++_operation;
    if (_currentAsset == sound.asset) {
      await _stopAudio();
      return;
    }

    try {
      if (widget.soundStopOverride != null &&
          widget.soundPlayOverride != null) {
        if (_currentAsset != null) {
          await widget.soundStopOverride!();
        }
        if (!mounted || operation != _operation) return;
        await widget.soundPlayOverride?.call(sound.asset);
      } else {
        await _player.stop();
        await _player.setReleaseMode(ReleaseMode.loop);
        await _player.setVolume(1);
        await _player.play(AssetSource('sounds/${sound.asset}'));
      }
      if (!mounted || operation != _operation) return;
      setState(() {
        _currentAsset = sound.asset;
      });
    } on Exception catch (error) {
      if (!mounted || operation != _operation) return;
      debugPrint('Quiet Corner audio playback failed (${error.runtimeType}).');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This sound is not available right now.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiet Corner'),
        actions: [
          if (_currentAsset != null)
            IconButton(
              tooltip: 'Stop ambient sound',
              onPressed: _stopAudio,
              icon: const Icon(Icons.stop_circle_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Space.lg),
          children: [
            Text(
              'A moment to simply be.',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: Space.sm),
            Text(
              'Stay for a moment, leave whenever you like.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Space.xl),
            ..._sounds.map((sound) => _buildSoundCard(sound, theme, colors)),
            const SizedBox(height: Space.lg),
            Semantics(
              label: 'No timer or progress is used in Quiet Corner',
              child: Text(
                'No timer. No task to finish.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoundCard(
    _QuietSound sound,
    ThemeData theme,
    ColorScheme colors,
  ) {
    final isPlaying = _currentAsset == sound.asset;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: Semantics(
        button: true,
        label: isPlaying
            ? '${sound.title} playing. Activate to stop.'
            : '${sound.title}. Activate to play.',
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _toggleSound(sound),
            borderRadius: Corner.cardRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.md,
              ),
              child: Row(
                children: [
                  Icon(
                    sound.icon,
                    size: 28,
                    color: isPlaying ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sound.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isPlaying ? 'Playing' : sound.subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isPlaying
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_fill_rounded,
                    color: colors.primary,
                    semanticLabel: isPlaying ? 'Stop sound' : 'Play sound',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuietSound {
  const _QuietSound({
    required this.title,
    required this.subtitle,
    required this.asset,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String asset;
  final IconData icon;
}
