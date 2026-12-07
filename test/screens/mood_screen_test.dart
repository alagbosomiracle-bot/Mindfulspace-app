import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/data/mood_messages.dart';
import 'package:mindfulspace_app/screens/mood_history_screen.dart';
import 'package:mindfulspace_app/screens/mood_screen.dart';
import 'package:mindfulspace_app/services/mood_service.dart';

void main() {
  testWidgets('mood tiles remain readable at 200 percent text scaling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(2),
        ),
        child: _app(MoodScreen(moodService: _FakeMoodService())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Happy'), findsOneWidget);
    expect(find.text('Anxious'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('failed mood save preserves selection and allows retry', (
    tester,
  ) async {
    var saveAttempts = 0;
    final service = _FakeMoodService(
      latestMood: 'Happy',
      saveMood: (_) async {
        saveAttempts++;
        if (saveAttempts == 1) {
          throw Exception('private server detail');
        }
      },
    );

    await tester.pumpWidget(_app(MoodScreen(moodService: service)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sad'));
    await tester.pumpAndSettle();

    expect(saveAttempts, 1);
    expect(
      find.text('Unable to save your mood. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('private server detail'), findsNothing);
    expect(find.text(moodMessages['Sad']!), findsOneWidget);

    await tester.tap(find.text('Sad'));
    await tester.pumpAndSettle();
    expect(saveAttempts, 2);
  });

  testWidgets('duplicate taps are blocked while save is pending', (
    tester,
  ) async {
    final completer = Completer<void>();
    var saveAttempts = 0;
    final service = _FakeMoodService(
      saveMood: (_) {
        saveAttempts++;
        return completer.future;
      },
    );

    await tester.pumpWidget(_app(MoodScreen(moodService: service)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Happy'));
    await tester.pump();
    await tester.tap(find.text('Happy'));
    await tester.pump();

    expect(saveAttempts, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Loved'));
    await tester.pumpAndSettle();
    expect(saveAttempts, 2);
  });

  testWidgets('mood load failure shows a retry state', (tester) async {
    var loadAttempts = 0;
    final service = _FakeMoodService(
      historyLoader: () async {
        loadAttempts++;
        if (loadAttempts == 1) {
          throw Exception('private server detail');
        }
        return [];
      },
    );

    await tester.pumpWidget(_app(MoodScreen(moodService: service)));
    await tester.pumpAndSettle();

    expect(find.text("We couldn't load your mood data."), findsOneWidget);
    expect(find.textContaining('private server detail'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(loadAttempts, 2);
    expect(find.text('Your check-ins will live here.'), findsOneWidget);
  });

  testWidgets(
    'mood history supports error, retry and local date presentation',
    (tester) async {
      var loadAttempts = 0;
      final service = _FakeMoodService(
        historyLoader: () async {
          loadAttempts++;
          if (loadAttempts == 1) {
            throw Exception('private server detail');
          }
          return [
            {
              'mood': 'Happy',
              'created_at': DateTime.utc(2026, 12, 1, 8).toIso8601String(),
            },
          ];
        },
      );

      await tester.pumpWidget(_app(MoodHistoryScreen(moodService: service)));
      await tester.pumpAndSettle();

      expect(find.text("We couldn't load your mood history."), findsOneWidget);
      expect(find.textContaining('private server detail'), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(loadAttempts, 2);
      expect(find.text('Happy'), findsOneWidget);
      expect(find.textContaining('2026'), findsOneWidget);
    },
  );

  testWidgets('mood controls remain readable in light and dark themes', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final service = _FakeMoodService();
      await tester.pumpWidget(
        _app(MoodScreen(moodService: service), brightness: brightness),
      );
      await tester.pumpAndSettle();

      expect(find.text('How are you feeling today?'), findsOneWidget);
      expect(find.text('Happy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}

Widget _app(Widget home, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: home,
  );
}

class _FakeMoodService implements MoodService {
  final String? latestMood;
  final Future<void> Function(String mood)? saveMoodHandler;
  final Future<List<Map<String, dynamic>>> Function()? historyLoader;

  _FakeMoodService({
    this.latestMood,
    Future<void> Function(String mood)? saveMood,
    this.historyLoader,
  }) : saveMoodHandler = saveMood;

  @override
  String? get activeUserId => 'test-user';

  @override
  Future<void> saveMood(String mood) => saveMoodOverride(mood);

  Future<void> saveMoodOverride(String mood) =>
      saveMoodHandler?.call(mood) ?? Future<void>.value();

  @override
  Future<String?> getLatestMood() async => latestMood;

  @override
  Future<List<Map<String, dynamic>>> getMoodHistory() =>
      historyLoader?.call() ?? Future<List<Map<String, dynamic>>>.value([]);

  @override
  Future<Map<String, int>> getMoodCounts() async => {};
}
