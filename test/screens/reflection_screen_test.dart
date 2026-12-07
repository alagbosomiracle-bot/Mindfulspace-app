import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/reflection_screen.dart';
import 'package:mindfulspace_app/theme/app_theme.dart';

void main() {
  testWidgets('reflection loading, error, retry and empty states', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      _app(
        ReflectionScreen(
          userId: 'test-user',
          journalLoader: () async {
            attempts++;
            if (attempts == 1) throw Exception('private detail');
            return [];
          },
          moodLoader: () async => 'No Mood',
          meditationLoader: () async => 0,
          streakLoader: () async => 0,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("We couldn't load your reflection."), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(find.textContaining('private detail'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('No reflections yet.'), findsOneWidget);
  });

  testWidgets('reflection displays successful records and theme surfaces', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        _app(
          ReflectionScreen(
            userId: 'test-user',
            journalLoader: () async => [
              {
                'id': 1,
                'content': 'A meaningful reflection',
                'mood': '🌿',
                'created_at': DateTime.utc(2026, 12, 1, 8).toIso8601String(),
              },
            ],
            moodLoader: () async => 'Loved',
            meditationLoader: () async => 15,
            streakLoader: () async => 4,
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('A meaningful reflection'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('reflection account switching discards stale responses', (
    tester,
  ) async {
    final oldLoad = Completer<List<Map<String, dynamic>>>();
    await tester.pumpWidget(
      _app(
        ReflectionScreen(
          userId: 'old-user',
          journalLoader: () => oldLoad.future,
          moodLoader: () async => 'Sad',
          meditationLoader: () async => 5,
          streakLoader: () async => 1,
        ),
      ),
    );
    await tester.pump();

    await tester.pumpWidget(
      _app(
        ReflectionScreen(
          userId: 'new-user',
          journalLoader: () async => [],
          moodLoader: () async => 'No Mood',
          meditationLoader: () async => 0,
          streakLoader: () async => 0,
        ),
      ),
    );
    await tester.pumpAndSettle();
    oldLoad.complete([
      {
        'id': 99,
        'content': 'old account reflection',
        'mood': '😔',
        'created_at': DateTime.utc(2026, 12, 1).toIso8601String(),
      },
    ]);
    await tester.pumpAndSettle();

    expect(find.text('old account reflection'), findsNothing);
    expect(find.text('No reflections yet.'), findsOneWidget);
  });
}

Widget _app(Widget home, {Brightness brightness = Brightness.light}) {
  final theme = brightness == Brightness.light
      ? AppTheme.lightTheme
      : AppTheme.darkTheme;
  return MaterialApp(theme: theme, home: home);
}
