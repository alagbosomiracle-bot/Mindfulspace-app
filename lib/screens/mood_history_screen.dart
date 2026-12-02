import 'package:flutter/material.dart';
import '../services/mood_service.dart';

class MoodHistoryScreen extends StatefulWidget {
  final String? userId;
  final MoodService? moodService;

  const MoodHistoryScreen({
    super.key,
    this.userId,
    this.moodService,
  });

  @override
  State<MoodHistoryScreen> createState() => _MoodHistoryScreenState();
}

class _MoodHistoryScreenState extends State<MoodHistoryScreen> {
  late MoodService _moodService;

  List<Map<String, dynamic>> moodHistory = [];
  bool isLoading = true;
  bool loadError = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _moodService =
        widget.moodService ?? MoodService(userId: widget.userId);
    loadMoodHistory();
  }

  @override
  void didUpdateWidget(covariant MoodHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(oldWidget.moodService, widget.moodService)) {
      _loadGeneration++;
      setState(() {
        isLoading = true;
        loadError = false;
        moodHistory = [];
      });
      _moodService =
          widget.moodService ?? MoodService(userId: widget.userId);
      loadMoodHistory();
    }
  }

  Future<void> loadMoodHistory() async {
    final generation = ++_loadGeneration;
    final userId = widget.userId ?? _moodService.activeUserId;
    setState(() {
      isLoading = true;
      loadError = false;
    });

    try {
      final data = await _moodService.getMoodHistory();

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_moodService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        moodHistory = data;
        isLoading = false;
        loadError = false;
      });
    } catch (error) {
      debugPrint('Mood history load failed (${error.runtimeType}).');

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

  String getMoodEmoji(String mood) {
    switch (mood) {
      case 'Happy':
        return '😊';
      case 'Sad':
        return '😔';
      case 'Anxious':
        return '😰';
      case 'Angry':
        return '😡';
      case 'Tired':
        return '😴';
      case 'Loved':
        return '🥰';
      default:
        return '🌿';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mood History'),
        centerTitle: true,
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
                          "We couldn't load your mood history.",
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
                          onPressed: loadMoodHistory,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
          : moodHistory.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(30),
                    child: Text(
                      'No mood records yet.\n\n'
                      'Start tracking your mood to see your journey.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.5,
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: loadMoodHistory,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: moodHistory.length,
                    itemBuilder: (context, index) {
                      final record = moodHistory[index];

                      final mood = record['mood'].toString();
                      final createdAt =
                          record['created_at'].toString();

                      return Card(
                        margin: const EdgeInsets.only(bottom: 15),
                        elevation: 2,
                        color: colors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: colors.outlineVariant.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Row(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                    color: colors.primary.withValues(alpha: 0.12),
                                  borderRadius:
                                      BorderRadius.circular(17),
                                ),
                                child: Center(
                                  child: Text(
                                    getMoodEmoji(mood),
                                    style: const TextStyle(
                                      fontSize: 30,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 15),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      mood,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),

                                    const SizedBox(height: 6),

                                    Text(
                                      formatDate(createdAt),
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              Text(
                                formatTime(createdAt),
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}