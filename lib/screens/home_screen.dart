import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/theme_controller.dart';
import '../services/auth_service.dart';
import '../services/dashboard_service.dart';
import '../services/notification_service.dart';
import '../widgets/premium_header.dart';
import '../widgets/growth_garden_card.dart';
import '../widgets/wellness_card.dart';
import '../widgets/daily_quote_card.dart';
import '../widgets/dashboard_card.dart';

import 'journal_screen.dart';
import 'gratitude_screen.dart';
import 'mood_screen.dart';
import 'meditation_screen.dart';
import 'affirmation_screen.dart';
import 'reflection_screen.dart';
import 'settings_screen.dart';
import 'breathe_screen.dart';
import 'quiet_corner_screen.dart';

class HomeScreen extends StatefulWidget {
  final ThemeController themeController;
  final String userId;
  final AuthService? authService;
  final DailyReminderService? notificationService;

  const HomeScreen({
    super.key,
    required this.themeController,
    required this.userId,
    this.authService,
    this.notificationService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late DashboardService dashboardService;
  late AuthService _authService;
  late final DailyReminderService _notificationService;

  int journalCount = 0;
  String latestMood = 'No Mood';
  int meditationMinutes = 0;
  int dayStreak = 0;

  bool loading = true;
  bool loadError = false;
  String displayName = 'Friend';
  int gardenRefreshTrigger = 0;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? SupabaseAuthService();
    _notificationService = widget.notificationService ?? DailyReminderService();
    dashboardService = DashboardService(userId: widget.userId);
    loadDashboard();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        !identical(oldWidget.authService, widget.authService)) {
      _loadGeneration++;
      setState(() {
        journalCount = 0;
        latestMood = 'No Mood';
        meditationMinutes = 0;
        dayStreak = 0;
        displayName = 'Friend';
        gardenRefreshTrigger++;
        loading = true;
        loadError = false;
      });
      dashboardService = DashboardService(userId: widget.userId);
      _authService = widget.authService ?? SupabaseAuthService();
      loadDashboard();
    }
  }

  Future<void> loadDashboard() async {
    final generation = ++_loadGeneration;
    final userId = widget.userId;
    if (loadError) {
      setState(() {
        loading = true;
        loadError = false;
      });
    }

    try {
      final results = await Future.wait<dynamic>([
        _authService.getCurrentUserName(),
        dashboardService.getJournalCount(),
        dashboardService.getLatestMood(),
        dashboardService.getMeditationMinutes(),
        dashboardService.getDayStreak(),
      ]);

      if (!mounted ||
          generation != _loadGeneration ||
          widget.userId != userId ||
          Supabase.instance.client.auth.currentUser?.id != userId) {
        return;
      }

      final name = results[0] as String?;
      final journals = results[1] as int;
      final mood = results[2] as String;
      final meditation = results[3] as int;
      final streak = results[4] as int;

      setState(() {
        displayName = name?.trim().isNotEmpty == true ? name!.trim() : 'Friend';
        journalCount = journals;
        latestMood = mood;
        meditationMinutes = meditation;
        dayStreak = streak;
        loading = false;
        loadError = false;
      });
    } catch (error) {
      debugPrint('Dashboard refresh failed (${error.runtimeType}).');

      if (!mounted ||
          generation != _loadGeneration ||
          widget.userId != userId) {
        return;
      }

      setState(() {
        loadError = true;
        loading = false;
      });
    }
  }

  String getGreeting() {
    final hour = DateTime.now().hour;

    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> refreshAfterScreenReturn({bool refreshGarden = false}) async {
    if (!mounted) return;

    if (refreshGarden) {
      setState(() {
        gardenRefreshTrigger++;
      });
    }

    await loadDashboard();
  }

  Future<void> openJournal() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => JournalScreen(userId: widget.userId)),
    );

    await refreshAfterScreenReturn(refreshGarden: true);
  }

  Future<void> openGratitude() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GratitudeScreen(userId: widget.userId),
      ),
    );
  }

  Future<void> openMood() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MoodScreen(userId: widget.userId)),
    );

    await refreshAfterScreenReturn();
  }

  Future<void> openMeditation() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MeditationScreen(userId: widget.userId),
      ),
    );

    await refreshAfterScreenReturn();
  }

  Future<void> openQuietCorner() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const QuietCornerScreen()),
    );
  }

  Future<void> openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          themeController: widget.themeController,
          authService: _authService,
          userId: widget.userId,
          notificationService: _notificationService,
          onProfileUpdated: loadDashboard,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = displayName;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: loadDashboard,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Welcome section and settings
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: PremiumHeader(greeting: getGreeting(), name: name),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Material(
                        color: colors.surface,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Settings',
                          onPressed: openSettings,
                          icon: const Icon(Icons.settings_outlined),
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                // Growth Garden
                _SectionHeading(
                  title: 'Your Growth Garden',
                  subtitle: 'Small steps help you grow.',
                ),
                const SizedBox(height: 14),

                GrowthGardenCard(
                  refreshTrigger: gardenRefreshTrigger,
                  userId: widget.userId,
                ),

                const SizedBox(height: 30),

                // Wellness overview
                _SectionHeading(
                  title: 'Your wellness',
                  subtitle: 'A little progress is still progress.',
                ),
                const SizedBox(height: 14),

                if (loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (loadError)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: const Text(
                          'Your wellness summary could not be loaded.',
                        ),
                      ),
                      TextButton(
                        onPressed: loadDashboard,
                        child: const Text('Retry'),
                      ),
                    ],
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale =
                          MediaQuery.textScalerOf(context).scale(16) / 16;
                      final columns =
                          constraints.maxWidth < 360 || textScale > 1.3 ? 1 : 2;
                      return GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: columns == 1 ? 2.4 : 1.08,
                        children: [
                          WellnessCard(
                            icon: Icons.local_fire_department_rounded,
                            title: 'Day streak',
                            value: '$dayStreak',
                            color: const Color(0xFFE59A54),
                          ),
                          WellnessCard(
                            icon: Icons.favorite_rounded,
                            title: 'Latest mood',
                            value: latestMood,
                            color: const Color(0xFFD77B9A),
                          ),
                          WellnessCard(
                            icon: Icons.menu_book_rounded,
                            title: 'Journal entries',
                            value: '$journalCount',
                            color: const Color(0xFF8670C9),
                          ),
                          WellnessCard(
                            icon: Icons.self_improvement_rounded,
                            title: 'Meditation',
                            value: '${meditationMinutes}m',
                            color: const Color(0xFF5A9F91),
                          ),
                        ],
                      );
                    },
                  ),

                const SizedBox(height: 30),

                // Daily inspiration
                const DailyQuoteCard(),

                const SizedBox(height: 30),

                // Quick actions
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    const _SectionHeading(
                      title: 'Quick actions',
                      subtitle: 'Choose what you need today.',
                    ),
                    TextButton.icon(
                      onPressed: openGratitude,
                      icon: const Icon(Icons.spa_outlined, size: 18),
                      label: const Text('Gratitude'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                LayoutBuilder(
                  builder: (context, constraints) {
                    final textScale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    final columns =
                        constraints.maxWidth < 360 || textScale > 1.3 ? 1 : 2;
                    return GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: columns,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: columns == 1 ? 1.8 : 0.98,
                      children: [
                        DashboardCard(
                          icon: Icons.menu_book_rounded,
                          title: 'Journal',
                          subtitle: 'Write freely',
                          onTap: openJournal,
                        ),
                        DashboardCard(
                          icon: Icons.favorite_rounded,
                          title: 'Mood',
                          subtitle: 'Check in with yourself',
                          onTap: openMood,
                        ),
                        DashboardCard(
                          icon: Icons.self_improvement_rounded,
                          title: 'Meditation',
                          subtitle: 'Pause and breathe',
                          onTap: openMeditation,
                        ),
                        DashboardCard(
                          icon: Icons.air_rounded,
                          title: 'Guided breathing',
                          subtitle: 'A gentle breathing rhythm',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const BreatheScreen(),
                              ),
                            );
                          },
                        ),
                        DashboardCard(
                          icon: Icons.history_rounded,
                          title: 'Reflection',
                          subtitle: 'Look at your journey',
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ReflectionScreen(userId: widget.userId),
                              ),
                            );
                            await refreshAfterScreenReturn();
                          },
                        ),
                        DashboardCard(
                          icon: Icons.auto_awesome_rounded,
                          title: 'Affirmations',
                          subtitle: 'Words to encourage you',
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    AffirmationScreen(userId: widget.userId),
                              ),
                            );
                            await refreshAfterScreenReturn();
                          },
                        ),
                        DashboardCard(
                          icon: Icons.spa_outlined,
                          title: 'Quiet Corner',
                          subtitle: 'Pause for a moment',
                          onTap: openQuietCorner,
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 20),

                Center(
                  child: Text(
                    'Take your time. You are growing.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeading({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
