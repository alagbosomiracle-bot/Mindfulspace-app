
import 'package:flutter/material.dart';

class MeditationTimer extends StatelessWidget {
  final String time;

  const MeditationTimer({
    super.key,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text(
      time,
      textAlign: TextAlign.center,
      style: theme.textTheme.headlineLarge?.copyWith(
        fontSize: 42,
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.onSurface,
      ),
    );
  }
}

