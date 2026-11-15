
import 'package:flutter/material.dart';

import '../data/daily_quotes.dart';
import '../theme/design_tokens.dart';

class DailyQuoteCard extends StatelessWidget {
  const DailyQuoteCard({super.key});

  String getDailyQuote() {
    final now = DateTime.now();
    final dateKey = now.year * 10000 + now.month * 100 + now.day;
    final index = dateKey % dailyQuotes.length;

    return dailyQuotes[index];
  }

  @override
  Widget build(BuildContext context) {
    final quote = getDailyQuote();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        borderRadius: Corner.cardRadius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF8170C8),
            Color(0xFF6750A4),
            Color(0xFF514080),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6750A4).withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -8,
            top: -18,
            child: Icon(
              Icons.format_quote_rounded,
              size: 112,
              color: Colors.white.withValues(alpha: 0.09),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: Corner.smallRadius,
                    ),
                    child: const Icon(
                      Icons.spa_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  const Expanded(
                    child: Text(
                      'DAILY INSPIRATION',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 19,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ],
              ),
              const SizedBox(height: Space.lg),
              const Icon(
                Icons.format_quote_rounded,
                color: Color(0xFFDCD3FF),
                size: 42,
              ),
              const SizedBox(height: Space.sm),
              Text(
                quote,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  height: 1.55,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: Space.lg),
              Container(
                width: 42,
                height: 3,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCD3FF),
                  borderRadius: BorderRadius.circular(Corner.small),
                ),
              ),
              const SizedBox(height: Space.sm),
              Text(
                'A gentle reminder for your journey',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
