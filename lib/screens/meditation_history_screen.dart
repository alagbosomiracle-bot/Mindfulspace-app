import 'package:flutter/material.dart';
import '../services/meditation_service.dart';

class MeditationHistoryScreen extends StatefulWidget {
  final String? userId;
  final MeditationService? meditationService;

  const MeditationHistoryScreen({
    super.key,
    this.userId,
    this.meditationService,
  });

  @override
  State<MeditationHistoryScreen> createState() =>
      _MeditationHistoryScreenState();
}

class _MeditationHistoryScreenState
    extends State<MeditationHistoryScreen> {
  late MeditationService _meditationService;

  List<Map<String, dynamic>> meditationHistory = [];
  bool isLoading = true;
  bool loadError = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _meditationService =
        widget.meditationService ??
        MeditationService(userId: widget.userId);
    loadMeditationHistory();
  }

  @override
  void didUpdateWidget(covariant MeditationHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(
          oldWidget.meditationService,
          widget.meditationService,
        )) {
      _loadGeneration++;
      setState(() {
        isLoading = true;
        loadError = false;
        meditationHistory = [];
      });
      _meditationService =
          widget.meditationService ??
          MeditationService(userId: widget.userId);
      loadMeditationHistory();
    }
  }

  Future<void> loadMeditationHistory() async {
    final generation = ++_loadGeneration;
    final userId = widget.userId ?? _meditationService.activeUserId;

    setState(() {
      isLoading = true;
      loadError = false;
    });

    try {
      final data =
          await _meditationService.getMeditationHistory();

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_meditationService.activeUserId ?? userId)) {
        return;
      }

      setState(() {
        meditationHistory = data;
        isLoading = false;
        loadError = false;
      });
    } catch (error) {
      debugPrint('Meditation history load failed (${error.runtimeType}).');

      if (!mounted ||
          generation != _loadGeneration ||
          userId != (_meditationService.activeUserId ?? userId)) {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meditation History'),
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
                          "We couldn't load your meditation history.",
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
                          onPressed: loadMeditationHistory,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
          : RefreshIndicator(
              onRefresh: loadMeditationHistory,
              child: meditationHistory.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 180),
                        Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No meditation sessions yet.\n\n'
                              'Complete a meditation session to begin your journey. 🌿',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(20),
                      itemCount: meditationHistory.length,
                      itemBuilder: (context, index) {
                        final record = meditationHistory[index];

                        final minutes =
                            (record['minutes'] as num).toInt();

                        final createdAt =
                            record['created_at'].toString();

                        return Card(
                          margin:
                              const EdgeInsets.only(bottom: 15),
                          elevation: 2,
                          color: colors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(20),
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
                                    color: colors.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius:
                                        BorderRadius.circular(18),
                                  ),
                                  child: Icon(
                                    Icons.self_improvement,
                                    size: 30,
                                    color: colors.primary,
                                  ),
                                ),

                                const SizedBox(width: 15),

                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$minutes-minute meditation',
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight:
                                              FontWeight.bold,
                                        ),
                                      ),

                                      const SizedBox(height: 5),

                                      Text(
                                        formatDate(createdAt),
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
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