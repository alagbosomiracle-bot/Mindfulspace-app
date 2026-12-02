
import 'package:flutter/material.dart';

import '../data/mood_messages.dart';
import '../services/mood_service.dart';
import 'mood_history_screen.dart';

class MoodScreen extends StatefulWidget {
  final String? userId;
  final MoodService? moodService;

  const MoodScreen({super.key, this.userId, this.moodService});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  late MoodService _moodService;

  String? selectedMood;
  String? affirmation;

  List<Map<String, dynamic>> moodHistory = [];

  bool isLoading = true;
  bool isSaving = false;
  bool loadError = false;
  int _loadGeneration = 0;

  final List<Map<String, String>> moods = [
    {'emoji': '😊', 'name': 'Happy'},
    {'emoji': '😔', 'name': 'Sad'},
    {'emoji': '😰', 'name': 'Anxious'},
    {'emoji': '😡', 'name': 'Angry'},
    {'emoji': '😴', 'name': 'Tired'},
    {'emoji': '🥰', 'name': 'Loved'},
  ];

  @override
  void initState() {
    super.initState();
    _moodService =
        widget.moodService ?? MoodService(userId: widget.userId);
    loadMoodData();
  }

  @override
  void didUpdateWidget(covariant MoodScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(oldWidget.moodService, widget.moodService)) {
      _loadGeneration++;
      setState(() {
        isLoading = true;
        isSaving = false;
        loadError = false;
        selectedMood = null;
        affirmation = null;
        moodHistory = [];
      });
      _moodService =
          widget.moodService ?? MoodService(userId: widget.userId);
      loadMoodData();
    }
  }

  Future<void> loadMoodData() async {
    final generation = ++_loadGeneration;
    final userId = widget.userId ?? _moodService.activeUserId;

    if (mounted) {
      setState(() {
        isLoading = true;
        loadError = false;
      });
    }

    try {
      final results = await Future.wait([
        _moodService.getLatestMood(),
        _moodService.getMoodHistory(),
      ]);
      final latestMood = results[0] as String?;
      final history = results[1] as List<Map<String, dynamic>>;

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_moodService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        selectedMood = latestMood;
        affirmation =
            latestMood == null ? null : moodMessages[latestMood];
        moodHistory = history;
        isLoading = false;
        loadError = false;
      });
    } catch (error) {
      debugPrint('Mood data load failed (${error.runtimeType}).');

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_moodService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        isLoading = false;
        loadError = true;
      });
    }
  }

  Future<void> selectMood(String mood) async {
    if (isSaving) return;

    final generation = ++_loadGeneration;
    final userId = widget.userId ?? _moodService.activeUserId;
    setState(() {
      selectedMood = mood;
      affirmation = moodMessages[mood];
      isSaving = true;
    });

    try {
      await _moodService.saveMood(mood);
    } catch (error) {
      debugPrint('Mood save failed (${error.runtimeType}).');

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_moodService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to save your mood. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!mounted ||
        generation != _loadGeneration ||
        userId != (_moodService.activeUserId ?? userId)) {
      return;
    }

    var historyRefreshed = true;
    try {
      final history = await _moodService.getMoodHistory();
      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_moodService.activeUserId ?? userId)) {
        return;
      }
      setState(() {
        moodHistory = history;
      });
    } catch (error) {
      historyRefreshed = false;
      debugPrint('Mood history refresh failed (${error.runtimeType}).');
    }

    if (!mounted) return;
    setState(() {
      isSaving = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          historyRefreshed
              ? 'Mood saved: $mood'
              : 'Mood saved, but your history could not refresh. Try again.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String getMoodEmoji(String mood) {
    for (final item in moods) {
      if (item['name'] == mood) {
        return item['emoji']!;
      }
    }

    return '💜';
  }

  String formatDate(String dateString) {
    final date = DateTime.tryParse(dateString)?.toLocal();
    if (date == null) return 'Date unavailable';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String formatTime(String dateString) {
    final date = DateTime.tryParse(dateString)?.toLocal();
    if (date == null) return 'Time unavailable';

    final hour = date.hour == 0
        ? 12
        : date.hour > 12
            ? date.hour - 12
            : date.hour;

    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Widget _buildMoodTile(
    BuildContext context,
    Map<String, String> mood,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final name = mood['name']!;
    final isSelected = selectedMood == name;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$name mood',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        width: 100,
        height: 108,
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [
                    colors.primary,
                    isDark
                        ? const Color(0xFF625B85)
                        : const Color(0xFF9B8BC5),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : colors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? colors.primary
                : colors.outlineVariant.withValues(alpha: 0.45),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: colors.primary.withValues(
                  alpha: isDark ? 0.18 : 0.15,
                ),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: isSaving ? null : () => selectMood(name),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  mood['emoji']!,
                  style: const TextStyle(fontSize: 32),
                ),
                const SizedBox(height: 9),
                Text(
                  name,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? Colors.white
                        : colors.onSurface,
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(height: 5),
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    Map<String, dynamic> record,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final mood = record['mood'].toString();
    final createdAt = record['created_at'].toString();

    return Card(
      elevation: 0,
      color: colors.surface,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(17),
              ),
              alignment: Alignment.center,
              child: Text(
                getMoodEmoji(mood),
                style: const TextStyle(fontSize: 29),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mood,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    formatDate(createdAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatTime(createdAt),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Mood Tracker'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: colors.onSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : loadError
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_off_outlined,
                          size: 36,
                          color: colors.error,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          "We couldn't load your mood data.",
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Check your connection and try again.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: loadMoodData,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
          : RefreshIndicator(
              onRefresh: loadMoodData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'How are you feeling today?',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Take a moment to check in with yourself.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 26),

                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: moods
                          .map((mood) => _buildMoodTile(context, mood))
                          .toList(),
                    ),

                    if (isSaving) ...[
                      const SizedBox(height: 16),
                      const Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ),
                      ),
                    ],

                    if (affirmation != null) ...[
                      const SizedBox(height: 30),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [
                                    colors.primary.withValues(alpha: 0.20),
                                    colors.surface,
                                  ]
                                : [
                                    const Color(0xFFEDE7F6),
                                    const Color(0xFFE8F3EF),
                                  ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: colors.primary,
                              size: 26,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'A message for you',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              affirmation!,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                height: 1.6,
                                color: colors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 34),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Mood Journey 💜',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                moodHistory.isEmpty
                                    ? 'Your check-ins will live here.'
                                    : '${moodHistory.length} mood records',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (moodHistory.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => MoodHistoryScreen(
                                    userId: widget.userId,
                                    moodService: _moodService,
                                  ),
                                ),
                              );

                              if (!mounted) return;

                              await loadMoodData();
                            },
                            child: const Text('View all'),
                          ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    if (moodHistory.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 32,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: colors.outlineVariant.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.spa_rounded,
                              size: 34,
                              color: colors.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'A little space for your feelings',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              'Choose a mood above to begin your journey. '
                              'There is no right or wrong way to feel.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.5,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ...moodHistory
                          .take(3)
                          .map((record) => _buildHistoryCard(
                                context,
                                record,
                              )),

                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
    );
  }
}
