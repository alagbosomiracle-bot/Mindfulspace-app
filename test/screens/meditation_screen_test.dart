import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/meditation_history_screen.dart';
import 'package:mindfulspace_app/screens/meditation_screen.dart';
import 'package:mindfulspace_app/services/meditation_service.dart';
import 'package:mindfulspace_app/widgets/breathing_circle.dart';

void main() {
  testWidgets('meditation breathing circle stops in reduced-motion mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(home: const BreathingCircle()),
      ),
    );
    await tester.pump(const Duration(seconds: 5));

    expect(tester.takeException(), isNull);
    expect(find.byType(BreathingCircle), findsOneWidget);
  });
  testWidgets('duration selection and stop reset the timer', (tester) async {
    _setLargeViewport(tester);
    final service = _FakeMeditationService();
    await tester.pumpWidget(_app(MeditationScreen(meditationService: service)));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('2 min'));
    await tester.pump();
    expect(find.text('02:00'), findsOneWidget);

    await tester.tap(find.text('Begin Meditation'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.stop_rounded));
    await tester.pump();
    expect(find.text('02:00'), findsOneWidget);
  });

  testWidgets('pause and resume keep one timer active', (tester) async {
    _setLargeViewport(tester);
    final service = _FakeMeditationService();
    await tester.pumpWidget(_app(MeditationScreen(meditationService: service)));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('2 min'));
    await tester.pump();
    await tester.tap(find.text('Begin Meditation'));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Pause'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Resume'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pause'), findsOneWidget);
  });

  testWidgets('stopping a meditation does not submit a session', (
    tester,
  ) async {
    _setLargeViewport(tester);
    var saveAttempts = 0;
    final service = _FakeMeditationService(
      saveSession: (_) async {
        saveAttempts++;
      },
    );

    await tester.pumpWidget(_app(MeditationScreen(meditationService: service)));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('2 min'));
    await tester.pump();
    await tester.tap(find.text('Begin Meditation'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.stop_rounded));
    await tester.pump();
    expect(saveAttempts, 0);
  });

  testWidgets(
    'meditation history supports error, retry and local presentation',
    (tester) async {
      var loadAttempts = 0;
      final service = _FakeMeditationService(
        historyLoader: () async {
          loadAttempts++;
          if (loadAttempts == 1) {
            throw Exception('private server detail');
          }
          return [
            {
              'minutes': 5,
              'created_at': DateTime.utc(2026, 12, 1, 8).toIso8601String(),
            },
          ];
        },
      );

      await tester.pumpWidget(
        _app(MeditationHistoryScreen(meditationService: service)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text("We couldn't load your meditation history."),
        findsOneWidget,
      );
      expect(find.textContaining('private server detail'), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(loadAttempts, 2);
      expect(find.text('5-minute meditation'), findsOneWidget);
    },
  );

  testWidgets('meditation controls remain readable in light and dark themes', (
    tester,
  ) async {
    _setLargeViewport(tester);
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final service = _FakeMeditationService();
      await tester.pumpWidget(
        _app(
          MeditationScreen(meditationService: service),
          brightness: brightness,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Meditation'), findsOneWidget);
      expect(find.text('Begin Meditation'), findsOneWidget);
      expect(find.text('Your atmosphere'), findsOneWidget);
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

void _setLargeViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _FakeMeditationService implements MeditationService {
  final Future<void> Function(int minutes)? saveSessionHandler;
  final Future<List<Map<String, dynamic>>> Function()? historyLoader;

  _FakeMeditationService({
    Future<void> Function(int minutes)? saveSession,
    this.historyLoader,
  }) : saveSessionHandler = saveSession;

  @override
  String? get activeUserId => 'test-user';

  @override
  Future<void> saveSession(int minutes) =>
      saveSessionHandler?.call(minutes) ?? Future<void>.value();

  @override
  Future<int> getTotalMinutes() async => 5;

  @override
  Future<List<Map<String, dynamic>>> getMeditationHistory() =>
      historyLoader?.call() ?? Future<List<Map<String, dynamic>>>.value([]);
}
