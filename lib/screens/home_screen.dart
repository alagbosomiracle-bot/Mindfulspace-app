import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/theme_controller.dart';
import '../services/auth_service.dart';
import '../services/dashboard_service.dart';
import '../widgets/premium_header.dart';
import '../widgets/growth_garden_card.dart';
import '../widgets/wellness_card.dart';
import '../widgets/daily_quote_card.dart';
import '../widgets/dashboard_card.dart';

import 'journal_screen.dart';
import 'mood_screen.dart';
import 'meditation_screen.dart';
import 'affirmation_screen.dart';
import 'reflection_screen.dart';
import 'settings_screen.dart';
import 'breathe_screen.dart';

class HomeScreen extends StatefulWidget {
  final ThemeController themeController;
  final String userId;
  final AuthService? authService;

  const HomeScreen({
    super.key,
    required this.themeController,
    required this.userId,
    this.authService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late DashboardService dashboardService;
  late AuthService _authService;

  int journalCount = 0;
  String latestMood = 'No Mood';
  int meditationMinutes = 0;
  int dayStreak = 0;

  bool loading = true;
  String displayName = 'Friend';
  int gardenRefreshTrigger = 0;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? SupabaseAuthService();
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
      });
      dashboardService = DashboardService(userId: widget.userId);
      _authService = widget.authService ?? SupabaseAuthService();
      loadDashboard();
    }
  }

  Future<void> loadDashboard() async {
    final generation = ++_loadGeneration;
    final userId = widget.userId;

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
      });
    } catch (error) {
      debugPrint('Dashboard refresh failed (${error.runtimeType}).');

      if (!mounted ||
          generation != _loadGeneration ||
          widget.userId != userId) {
        return;
      }

      setState(() {
        displayName = 'Friend';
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

  Future<void> refreshAfterScreenReturn() async {
    if (!mounted) return;

    setState(() {
      gardenRefreshTrigger++;
    });

    await loadDashboard();
  }

  Future<void> openJournal() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const JournalScreen()),
    );

    await refreshAfterScreenReturn();
  }

  Future<void> openMood() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MoodScreen(
          userId: widget.userId,
        ),
      ),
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

  void openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(themeController: widget.themeController),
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

                GrowthGardenCard(refreshTrigger: gardenRefreshTrigger),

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
                else
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 1.08,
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
                  ),

                const SizedBox(height: 30),

                // Daily inspiration
                const DailyQuoteCard(),

                const SizedBox(height: 30),

                // Quick actions
                _SectionHeading(
                  title: 'Quick actions',
                  subtitle: 'Choose what you need today.',
                ),
                const SizedBox(height: 14),

                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.98,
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
                            builder: (_) => const ReflectionScreen(),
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
                  ],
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
