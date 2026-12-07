import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/affirmation_controller.dart';
import '../widgets/affirmation_card.dart';

class AffirmationScreen extends StatefulWidget {
  final String? userId;
  final AffirmationController? controller;
  final Future<void> Function(String text)? onShare;

  const AffirmationScreen({
    super.key,
    this.userId,
    this.controller,
    this.onShare,
  });

  @override
  State<AffirmationScreen> createState() => _AffirmationScreenState();
}

class _AffirmationScreenState extends State<AffirmationScreen> {
  late final AffirmationController controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    controller =
        widget.controller ?? AffirmationController(userId: widget.userId);
  }

  @override
  void dispose() {
    if (_ownsController) controller.dispose();
    super.dispose();
  }

  Future<void> _toggleCurrentFavorite() async {
    final removing = controller.isFavorite;
    final changed = await controller.toggleFavorite();
    if (!mounted) return;

    final message = changed
        ? removing
              ? 'Removed from favorites.'
              : 'Added to favorites.'
        : controller.errorMessage ?? 'Unable to update favorites.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _removeFavorite(String affirmation) async {
    final changed = await controller.toggleFavorite(affirmation);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed
              ? 'Removed from favorites.'
              : controller.errorMessage ?? 'Unable to remove favorite.',
        ),
      ),
    );
  }

  Future<void> _shareCurrentAffirmation() async {
    final text = controller.currentAffirmation;
    try {
      if (widget.onShare != null) {
        await widget.onShare!(text);
      } else {
        await Share.share(text);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't share this affirmation.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Daily Affirmations'),
            centerTitle: true,
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Text(
                    "Today's Reminder ✨",
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 24),
                  AffirmationCard(text: controller.currentAffirmation),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stackButtons =
                          constraints.maxWidth < 350 ||
                          MediaQuery.textScalerOf(context).scale(1) > 1.1;
                      final favoriteButton = ElevatedButton.icon(
                        onPressed:
                            controller.isLoading ||
                                controller.isUpdatingFavorite
                            ? null
                            : _toggleCurrentFavorite,
                        icon: Icon(
                          controller.isFavorite
                              ? Icons.favorite
                              : Icons.favorite_border,
                        ),
                        label: Text(
                          controller.isFavorite ? 'Favorited' : 'Favorite',
                        ),
                      );
                      final shareButton = OutlinedButton.icon(
                        onPressed: _shareCurrentAffirmation,
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Share'),
                      );

                      if (stackButtons) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            favoriteButton,
                            const SizedBox(height: 12),
                            shareButton,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: favoriteButton),
                          const SizedBox(width: 12),
                          Expanded(child: shareButton),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: controller.nextAffirmation,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                      minimumSize: const Size(double.infinity, 54),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('New Affirmation'),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Favorites (${controller.favorites.length})',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (controller.isLoading)
                    const SizedBox(
                      height: 120,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (controller.hasLoadError)
                    SizedBox(height: 150, child: _buildLoadError(context))
                  else if (controller.favorites.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        'No favorite affirmations yet.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    )
                  else
                    ...controller.favorites.map(
                      (favorite) => Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: Icon(
                            Icons.favorite_rounded,
                            color: colors.error,
                          ),
                          title: Text(favorite),
                          trailing: IconButton(
                            tooltip: 'Remove from favorites',
                            onPressed: controller.isUpdatingFavorite
                                ? null
                                : () => _removeFavorite(favorite),
                            icon: controller.isUpdatingFavorite
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoadError(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, color: colors.error, size: 32),
          const SizedBox(height: 8),
          Text(
            'Favorites could not be loaded.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
            ),
          ),
          TextButton.icon(
            onPressed: controller.loadFavorites,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
