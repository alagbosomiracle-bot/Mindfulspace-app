import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/journal_entry.dart';
import '../services/journal_service.dart';
import '../services/dashboard_service.dart';
import '../widgets/reflection_card.dart';
import '../widgets/wellness_card.dart';

class ReflectionScreen extends StatefulWidget {
  const ReflectionScreen({
    super.key,
    this.userId,
    this.journalLoader,
    this.moodLoader,
    this.meditationLoader,
    this.streakLoader,
  });

  final String? userId;
  final Future<List<Map<String, dynamic>>> Function()? journalLoader;
  final Future<String> Function()? moodLoader;
  final Future<int> Function()? meditationLoader;
  final Future<int> Function()? streakLoader;

  @override
  State<ReflectionScreen> createState() => _ReflectionScreenState();
}

class _ReflectionScreenState extends State<ReflectionScreen> {
  JournalService? journalService;
  DashboardService? dashboardService;

  List<JournalEntry> entries = [];

  String latestMood = "No Mood";
  int meditationMinutes = 0;
  int dayStreak = 0;

  bool isLoading = true;
  bool loadError = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _bindServices();
    loadReflectionData();
  }

  void _bindServices() {
    journalService = widget.journalLoader == null
        ? JournalService(userId: widget.userId)
        : null;
    dashboardService =
        widget.moodLoader == null ||
            widget.meditationLoader == null ||
            widget.streakLoader == null
        ? DashboardService(userId: widget.userId)
        : null;
  }

  @override
  void didUpdateWidget(covariant ReflectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(oldWidget.journalLoader, widget.journalLoader) ||
        !identical(oldWidget.moodLoader, widget.moodLoader) ||
        !identical(oldWidget.meditationLoader, widget.meditationLoader) ||
        !identical(oldWidget.streakLoader, widget.streakLoader)) {
      _bindServices();
      _loadGeneration++;
      setState(() {
        entries = [];
        latestMood = "No Mood";
        meditationMinutes = 0;
        dayStreak = 0;
        isLoading = true;
        loadError = false;
      });
      loadReflectionData();
    }
  }

  Future<void> loadReflectionData() async {
    final generation = ++_loadGeneration;
    final userId =
        widget.userId ?? Supabase.instance.client.auth.currentUser?.id;

    if (mounted) {
      setState(() {
        isLoading = true;
        loadError = false;
      });
    }

    try {
      final journalData = widget.journalLoader != null
          ? await widget.journalLoader!()
          : await journalService!.getEntries();
      final mood = widget.moodLoader != null
          ? await widget.moodLoader!()
          : await dashboardService!.getLatestMood();
      final meditation = widget.meditationLoader != null
          ? await widget.meditationLoader!()
          : await dashboardService!.getMeditationMinutes();
      final streak = widget.streakLoader != null
          ? await widget.streakLoader!()
          : await dashboardService!.getDayStreak();

      if (!mounted ||
          generation != _loadGeneration ||
          userId !=
              (widget.userId ??
                  Supabase.instance.client.auth.currentUser?.id)) {
        return;
      }

      setState(() {
        entries = journalData.map((e) => JournalEntry.fromMap(e)).toList();

        latestMood = mood;
        meditationMinutes = meditation;
        dayStreak = streak;

        isLoading = false;
        loadError = false;
      });
    } catch (error) {
      debugPrint('Reflection data load failed (${error.runtimeType}).');

      if (!mounted ||
          generation != _loadGeneration ||
          userId !=
              (widget.userId ??
                  Supabase.instance.client.auth.currentUser?.id)) {
        return;
      }

      setState(() {
        isLoading = false;
        loadError = true;
      });
    }
  }

  String getReflectionMessage() {
    if (entries.isEmpty) {
      return "Your journey is just beginning. "
          "Start by writing your first reflection.";
    }

    if (entries.length == 1) {
      return "You've taken your first step. "
          "Keep checking in with yourself.";
    }

    if (entries.length < 5) {
      return "You're beginning to build a reflection habit. "
          "Keep going. 🌱";
    }

    if (entries.length < 10) {
      return "You're creating a meaningful record "
          "of your wellness journey. 🌿";
    }

    return "You've made reflection part of your journey. "
        "Keep growing. 💚";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text("Reflection"), centerTitle: true),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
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
                      "We couldn't load your reflection.",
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
                      onPressed: loadReflectionData,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: loadReflectionData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Your Wellness Journey 🌿",
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      "A look back at your progress and reflections.",
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 25),

                    // WELLNESS SUMMARY
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale =
                            MediaQuery.textScalerOf(context).scale(16) / 16;
                        final columns =
                            constraints.maxWidth < 360 || textScale > 1.3
                            ? 1
                            : 2;
                        return GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: columns,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: columns == 1 ? 2.4 : 1.1,
                          children: [
                            WellnessCard(
                              icon: Icons.menu_book,
                              title: "Reflections",
                              value: "${entries.length}",
                              color: Colors.deepPurple,
                            ),
                            WellnessCard(
                              icon: Icons.favorite,
                              title: "Latest Mood",
                              value: latestMood,
                              color: Colors.pink,
                            ),
                            WellnessCard(
                              icon: Icons.self_improvement,
                              title: "Meditation",
                              value: "${meditationMinutes}m",
                              color: Colors.teal,
                            ),
                            WellnessCard(
                              icon: Icons.local_fire_department,
                              title: "Day Streak",
                              value: "$dayStreak",
                              color: Colors.orange,
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 30),

                    // PROGRESS MESSAGE
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        color: colors.surface,
                        boxShadow: [
                          BoxShadow(
                            color:
                                (theme.brightness == Brightness.dark
                                        ? Colors.black
                                        : colors.primary)
                                    .withValues(alpha: 0.05),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("🌱", style: TextStyle(fontSize: 32)),

                          const SizedBox(width: 15),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Your Progress",
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                const SizedBox(height: 8),

                                Text(
                                  getReflectionMessage(),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 35),

                    // REFLECTIONS
                    Text(
                      "Your Reflections",
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      entries.isEmpty
                          ? "No reflections yet."
                          : "${entries.length} reflections recorded",
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 20),

                    if (entries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 50),
                        child: Center(
                          child: Text(
                            "Your reflection timeline is empty.\n\n"
                            "Start journaling to see your journey.",
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18, height: 1.5),
                          ),
                        ),
                      )
                    else
                      ...entries.map((entry) => ReflectionCard(entry: entry)),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
    );
  }
}
