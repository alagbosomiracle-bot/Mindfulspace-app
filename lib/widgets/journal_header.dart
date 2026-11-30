
import 'package:flutter/material.dart';

class JournalHeader extends StatelessWidget {
  const JournalHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    const lavender = Color(0xFF8B7BB5);
    const sage = Color(0xFFA9BDA5);

    final background = isDark
        ? const Color(0xFF35313D)
        : const Color(0xFFF1ECF7);

    final titleColor = isDark
        ? const Color(0xFFF4F0F7)
        : const Color(0xFF37323F);

    final subtitleColor = isDark
        ? const Color(0xFFC0B9CA)
        : const Color(0xFF827D87);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: lavender.withValues(
            alpha: isDark ? 0.25 : 0.12,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: lavender.withValues(
                alpha: isDark ? 0.22 : 0.14,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.auto_stories_rounded,
              color: lavender,
              size: 25,
            ),
          ),

          const SizedBox(height: 20),

          Text(
            'A space for your thoughts',
            style: TextStyle(
              color: titleColor,
              fontSize: 25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              height: 1.2,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            'Every feeling deserves a little space. '
            'Write freely, reflect gently, and be yourself.',
            style: TextStyle(
              color: subtitleColor,
              fontSize: 14,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 20),

          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: sage,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'YOUR PERSONAL REFLECTION SPACE',
                style: TextStyle(
                  color: subtitleColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
