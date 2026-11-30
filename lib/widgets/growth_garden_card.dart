
import 'package:flutter/material.dart';

import '../models/garden_stage.dart';
import '../services/garden_service.dart';
import '../theme/design_tokens.dart';

class GrowthGardenCard extends StatefulWidget {
  final int refreshTrigger;

  const GrowthGardenCard({
    super.key,
    this.refreshTrigger = 0,
  });

  @override
  State<GrowthGardenCard> createState() => _GrowthGardenCardState();
}

class _GrowthGardenCardState extends State<GrowthGardenCard> {
  final GardenService gardenService = GardenService();

  GardenStage stage = GardenStage.seed;
  int journals = 0;
  bool loading = true;

  static const Color _sage = Color(0xFFEAF1E7);
  static const Color _deepGreen = Color(0xFF466B55);
  static const Color _lavender = Color(0xFFEDE7F8);

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadGarden();
    });
  }

  @override
  void didUpdateWidget(covariant GrowthGardenCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      loadGarden();
    }
  }

  Future<void> loadGarden() async {
    try {
      final journalCount = await gardenService.getJournalCount();
      final gardenStage = await gardenService.getGardenStage();

      if (!mounted) return;

      setState(() {
        journals = journalCount;
        stage = gardenStage;
        loading = false;
      });
    } catch (error) {
      debugPrint('Growth garden load failed (${error.runtimeType}).');

      if (!mounted) return;

      setState(() {
        loading = false;
      });
    }
  }

  String stageEmoji() {
    switch (stage) {
      case GardenStage.seed:
        return '🌰';
      case GardenStage.sprout:
        return '🌱';
      case GardenStage.sapling:
        return '🌿';
      case GardenStage.tree:
        return '🌳';
      case GardenStage.blossom:
        return '🌸';
    }
  }

  String stageTitle() {
    switch (stage) {
      case GardenStage.seed:
        return 'Tiny Seed';
      case GardenStage.sprout:
        return 'Fresh Sprout';
      case GardenStage.sapling:
        return 'Growing Sapling';
      case GardenStage.tree:
        return 'Strong Tree';
      case GardenStage.blossom:
        return 'Blooming Garden';
    }
  }

  String stageMessage() {
    switch (stage) {
      case GardenStage.seed:
        return 'Every healing journey begins with one small step.';
      case GardenStage.sprout:
        return "You're showing up for yourself. Keep growing.";
      case GardenStage.sapling:
        return 'Your consistency is becoming something beautiful.';
      case GardenStage.tree:
        return 'Your emotional resilience is getting stronger every day.';
      case GardenStage.blossom:
        return "Look how far you've come. Your garden is flourishing.";
    }
  }

  double progress() {
    switch (stage) {
      case GardenStage.seed:
        return (journals / 3).clamp(0.0, 1.0);
      case GardenStage.sprout:
        return (journals / 7).clamp(0.0, 1.0);
      case GardenStage.sapling:
        return (journals / 15).clamp(0.0, 1.0);
      case GardenStage.tree:
        return (journals / 25).clamp(0.0, 1.0);
      case GardenStage.blossom:
        return 1.0;
    }
  }

  String progressText() {
    switch (stage) {
      case GardenStage.seed:
        return '$journals / 3 entries to sprout';
      case GardenStage.sprout:
        return '$journals / 7 entries to become a sapling';
      case GardenStage.sapling:
        return '$journals / 15 entries to become a strong tree';
      case GardenStage.tree:
        return '$journals / 25 entries to bloom';
      case GardenStage.blossom:
        return 'Your garden is fully blooming 🌸';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final gardenBackground =
        isDark ? const Color(0xFF28352D) : _sage;
    final gardenAccent =
        isDark ? const Color(0xFFB4D0B8) : _deepGreen;
    final gardenPrimaryText =
        isDark ? const Color(0xFFF0F4EF) : const Color(0xFF263B2D);
    final gardenSecondaryText =
        isDark ? const Color(0xFFC2CEC3) : const Color(0xFF5E6F61);
    final gardenPanel =
        isDark ? const Color(0xFF344238) : Colors.white;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: gardenBackground,
        borderRadius: Corner.cardRadius,
        border: Border.all(
          color: gardenAccent.withValues(alpha: 0.12),
        ),
        boxShadow: [
          BoxShadow(
            color: gardenAccent.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: loading
          ? SizedBox(
              height: 190,
              child: Center(
                child: CircularProgressIndicator(
                  color: gardenAccent,
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: gardenPanel.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.spa_rounded,
                            color: gardenAccent,
                            size: 17,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'YOUR GROWTH JOURNEY',
                            style: TextStyle(
                              color: gardenAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: gardenAccent,
                      size: 21,
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                Center(
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: gardenPanel.withValues(alpha: 0.90),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: gardenAccent.withValues(alpha: 0.20),
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      stageEmoji(),
                      style: const TextStyle(fontSize: 64),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                Text(
                  stageTitle(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: gardenPrimaryText,
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                    letterSpacing: -0.5,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  stageMessage(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: gardenSecondaryText,
                    height: 1.55,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 24),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: gardenPanel,
                    borderRadius: Corner.mediumRadius,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.eco_rounded,
                            size: 18,
                            color: gardenAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Your progress',
                              style: TextStyle(
                                color: gardenPrimaryText,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            '${(progress() * 100).round()}%',
                            style: TextStyle(
                              color: gardenAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      ClipRRect(
                        borderRadius: Corner.mediumRadius,
                        child: LinearProgressIndicator(
                          value: progress(),
                          minHeight: 9,
                          backgroundColor: isDark
                              ? const Color(0xFF46544A)
                              : _lavender,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(gardenAccent),
                        ),
                      ),

                      const SizedBox(height: 12),

                      Text(
                        progressText(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: gardenSecondaryText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
