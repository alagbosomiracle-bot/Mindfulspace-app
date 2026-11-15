
import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import 'fade_slide.dart';

class PremiumHeader extends StatelessWidget {
  final String greeting;
  final String name;

  const PremiumHeader({
    super.key,
    required this.greeting,
    required this.name,
  });

  @override
  Widget build(BuildContext context) {
    return FadeSlide(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(
          Space.lg,
          Space.lg,
          Space.md,
          Space.lg,
        ),
        decoration: BoxDecoration(
          borderRadius: Corner.largeRadius,
          gradient: const LinearGradient(
            colors: [
              Color(0xFF7965B5),
              Color(0xFF9281C3),
              Color(0xFFB0A5D4),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7965B5).withValues(alpha: 0.16),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.wb_sunny_outlined,
                  color: Colors.white,
                  size: 19,
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    greeting,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.md),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w700,
                height: 1.15,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: Space.md),
            Container(
              width: 36,
              height: 3,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(Corner.small),
              ),
            ),
            const SizedBox(height: Space.md),
            const Text(
              'Small steps every day create lasting change.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
