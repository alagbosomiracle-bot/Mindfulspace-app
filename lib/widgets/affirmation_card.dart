import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class AffirmationCard extends StatelessWidget {
  final String text;

  const AffirmationCard({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [colors.primaryContainer, colors.secondaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: colors.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Icon(Icons.auto_awesome, color: colors.primary, size: 40),

          const SizedBox(height: 25),

          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ],
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) return card;

    return card
        .animate()
        .fadeIn(duration: 600.ms)
        .scale(begin: const Offset(.9, .9));
  }
}
