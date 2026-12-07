import 'dart:async';

import 'package:flutter/material.dart';

import '../models/garden_stage.dart';
import '../services/garden_service.dart';
import '../theme/design_tokens.dart';

class GrowthGardenCard extends StatefulWidget {
  final int refreshTrigger;
  final String userId;
  final GardenService? gardenService;

  const GrowthGardenCard({
    super.key,
    this.refreshTrigger = 0,
    required this.userId,
    this.gardenService,
  });

  @override
  State<GrowthGardenCard> createState() => _GrowthGardenCardState();
}

class _GrowthGardenCardState extends State<GrowthGardenCard> {
  late GardenService gardenService;
  StreamSubscription<String?>? _authSubscription;

  GardenStage stage = GardenStage.seed;
  int journals = 0;
  bool loading = true;
  bool loadError = false;
  bool accountChanged = false;
  int _loadGeneration = 0;
  int _accountGeneration = 0;

  static const Color _sage = Color(0xFFEAF1E7);
  static const Color _deepGreen = Color(0xFF466B55);
  static const Color _lavender = Color(0xFFEDE7F8);

  @override
  void initState() {
    super.initState();
    gardenService =
        widget.gardenService ?? GardenService(userId: widget.userId);
    _listenForAccountChanges();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadGarden();
    });
  }

  @override
  void didUpdateWidget(covariant GrowthGardenCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.userId != widget.userId ||
        !identical(oldWidget.gardenService, widget.gardenService)) {
      _authSubscription?.cancel();
      _accountGeneration++;
      _loadGeneration++;
      gardenService =
          widget.gardenService ?? GardenService(userId: widget.userId);
      setState(() {
        stage = GardenStage.seed;
        journals = 0;
        loading = true;
        loadError = false;
        accountChanged = false;
      });
      _listenForAccountChanges();
      loadGarden();
    } else if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      loadGarden();
    }
  }

  void _listenForAccountChanges() {
    final service = gardenService;
    final ownerUserId = widget.userId;
    _authSubscription = service.authUserChanges.listen(
      (activeUserId) {
        if (!mounted ||
            !identical(service, gardenService) ||
            ownerUserId != widget.userId) {
          return;
        }
        if (activeUserId != ownerUserId) {
          _clearForAccountChange();
        }
      },
      onError: (Object _) {
        if (mounted &&
            identical(service, gardenService) &&
            ownerUserId == widget.userId) {
          _clearForAccountChange();
        }
      },
    );
  }

  void _clearForAccountChange() {
    if (!mounted || accountChanged) return;
    _accountGeneration++;
    _loadGeneration++;
    setState(() {
      stage = GardenStage.seed;
      journals = 0;
      loading = false;
      loadError = false;
      accountChanged = true;
    });
  }

  Future<void> loadGarden() async {
    if (accountChanged ||
        gardenService.ownerUserId != widget.userId ||
        gardenService.activeUserId != widget.userId) {
      _clearForAccountChange();
      return;
    }

    final generation = ++_loadGeneration;
    final accountGeneration = _accountGeneration;
    setState(() {
      loading = true;
      loadError = false;
    });

    try {
      final journalCount = await gardenService.getJournalCount();
      if (!mounted ||
          generation != _loadGeneration ||
          accountGeneration != _accountGeneration ||
          gardenService.ownerUserId != widget.userId ||
          gardenService.activeUserId != widget.userId) {
        return;
      }
      setState(() {
        journals = journalCount;
        stage = calculateGardenStage(journalCount);
        loading = false;
        loadError = false;
      });
    } on GardenAccountChangedException {
      _clearForAccountChange();
    } catch (error) {
      debugPrint('Growth garden load failed (${error.runtimeType}).');
      if (!mounted ||
          generation != _loadGeneration ||
          accountGeneration != _accountGeneration) {
        return;
      }
      if (gardenService.ownerUserId != widget.userId ||
          gardenService.activeUserId != widget.userId) {
        _clearForAccountChange();
        return;
      }
      setState(() {
        loading = false;
        loadError = true;
      });
    }
  }

  @override
  void dispose() {
    _accountGeneration++;
    _loadGeneration++;
    _authSubscription?.cancel();
    super.dispose();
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
        return 'A small beginning is worth noticing.';
      case GardenStage.sprout:
        return 'One journal entry at a time, this garden reflects your moments.';
      case GardenStage.sapling:
        return 'Your journal entries are taking shape here.';
      case GardenStage.tree:
        return 'This stage reflects the journal entries saved in your account.';
      case GardenStage.blossom:
        return 'Your garden is blooming with journal moments.';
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

    final gardenBackground = isDark ? const Color(0xFF28352D) : _sage;
    final gardenAccent = isDark ? const Color(0xFFB4D0B8) : _deepGreen;
    final gardenPrimaryText = isDark
        ? const Color(0xFFF0F4EF)
        : const Color(0xFF263B2D);
    final gardenSecondaryText = isDark
        ? const Color(0xFFC2CEC3)
        : const Color(0xFF5E6F61);
    final gardenPanel = isDark ? const Color(0xFF344238) : Colors.white;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: gardenBackground,
        borderRadius: Corner.cardRadius,
        border: Border.all(color: gardenAccent.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: gardenAccent.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: accountChanged
          ? SizedBox(
              height: 190,
              child: Center(
                child: Text(
                  'Sign in again to view this account’s growth garden.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: gardenSecondaryText),
                ),
              ),
            )
          : loading
          ? SizedBox(
              height: 190,
              child: Center(
                child: Semantics(
                  label: 'Loading growth garden',
                  child: CircularProgressIndicator(color: gardenAccent),
                ),
              ),
            )
          : loadError
          ? SizedBox(
              height: 190,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Your growth garden could not be loaded.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: gardenPrimaryText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No progress is shown until it can be confirmed.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: gardenSecondaryText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(onPressed: loadGarden, child: const Text('Retry')),
                ],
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
                          valueColor: AlwaysStoppedAnimation<Color>(
                            gardenAccent,
                          ),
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
