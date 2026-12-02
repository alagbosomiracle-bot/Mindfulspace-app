import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/breathe_screen.dart';

void main() {
  testWidgets('breathing instructions transition through four and six seconds',
      (tester) async {
    _setLargeViewport(tester);
    var elapsed = Duration.zero;
    await tester.pumpWidget(
      _app(BreatheScreen(elapsedTimeOverride: () => elapsed)),
    );

    await tester.tap(find.text('Begin exercise'));
    await tester.pump();
    expect(find.text('Breathe in gently'), findsOneWidget);

    elapsed = const Duration(seconds: 4);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Breathe out slowly'), findsOneWidget);
    expect(find.text('6 seconds'), findsOneWidget);

    elapsed = const Duration(seconds: 10);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Breathe in gently'), findsOneWidget);
  });

  testWidgets('pause and resume preserve remaining session time', (
    tester,
  ) async {
    _setLargeViewport(tester);
    var elapsed = Duration.zero;
    await tester.pumpWidget(
      _app(BreatheScreen(elapsedTimeOverride: () => elapsed)),
    );

    await tester.tap(find.text('Begin exercise'));
    elapsed = const Duration(seconds: 2);
    await tester.pump(const Duration(milliseconds: 100));
    final beforePause = tester.widget<Text>(
      find.textContaining('remaining').first,
    ).data;

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.textContaining('Paused'), findsOneWidget);
    elapsed = const Duration(seconds: 5);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(beforePause!), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
  });

  testWidgets('stopping resets the exercise without completing it', (
    tester,
  ) async {
    _setLargeViewport(tester);
    var elapsed = Duration.zero;
    await tester.pumpWidget(
      _app(BreatheScreen(elapsedTimeOverride: () => elapsed)),
    );

    await tester.tap(find.text('3 minutes'));
    await tester.pump();
    await tester.tap(find.text('Begin exercise'));
    elapsed = const Duration(seconds: 5);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Stop'));
    await tester.pump();

    expect(find.text('Begin exercise'), findsOneWidget);
    expect(find.text('1:00 remaining'), findsNothing);
    expect(find.text('Session complete'), findsNothing);
  });

  testWidgets('backgrounding pauses the guided breathing exercise', (
    tester,
  ) async {
    _setLargeViewport(tester);
    await tester.pumpWidget(_app(const BreatheScreen()));

    await tester.tap(find.text('Begin exercise'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(find.textContaining('Paused'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);
  });

  testWidgets('one-minute session completes with a calm completion state', (
    tester,
  ) async {
    _setLargeViewport(tester);
    var elapsed = Duration.zero;
    await tester.pumpWidget(
      _app(BreatheScreen(elapsedTimeOverride: () => elapsed)),
    );

    await tester.tap(find.text('Begin exercise'));
    elapsed = const Duration(minutes: 1);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Session complete'), findsOneWidget);
    expect(find.text('Begin again'), findsOneWidget);
  });

  testWidgets('breathing screen renders in light and dark themes', (
    tester,
  ) async {
    _setLargeViewport(tester);
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        _app(
          const BreatheScreen(),
          brightness: brightness,
        ),
      );
      await tester.pump();

      expect(find.text('Guided breathing'), findsOneWidget);
      expect(find.text('Breathe in gently'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('reduced motion keeps instructions available', (tester) async {
    _setLargeViewport(tester);
    var elapsed = Duration.zero;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: BreatheScreen(elapsedTimeOverride: () => elapsed),
        ),
      ),
    );

    await tester.tap(find.text('Begin exercise'));
    elapsed = const Duration(seconds: 4);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Breathe out slowly'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
