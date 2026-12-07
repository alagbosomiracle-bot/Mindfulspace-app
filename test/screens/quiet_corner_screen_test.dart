import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/quiet_corner_screen.dart';
import 'package:mindfulspace_app/theme/app_theme.dart';

void main() {
  testWidgets('Quiet Corner renders without a timer or task', (tester) async {
    await tester.pumpWidget(_app(const QuietCornerScreen()));

    expect(find.text('Quiet Corner'), findsOneWidget);
    expect(find.text('A moment to simply be.'), findsOneWidget);
    expect(find.text('No timer. No task to finish.'), findsOneWidget);
    expect(find.textContaining('remaining'), findsNothing);
  });

  testWidgets('ambient sound is user initiated and can be stopped', (
    tester,
  ) async {
    var playCalls = <String>[];
    var stopCalls = 0;

    await tester.pumpWidget(
      _app(
        QuietCornerScreen(
          soundPlayOverride: (asset) async {
            playCalls.add(asset);
          },
          soundStopOverride: () async {
            stopCalls++;
          },
        ),
      ),
    );

    expect(playCalls, isEmpty);
    await tester.tap(find.text('Gentle rain'));
    await tester.pump();
    expect(playCalls, ['rain.mp3']);

    await tester.tap(find.byTooltip('Stop ambient sound'));
    await tester.pump();
    expect(stopCalls, 1);
    expect(find.text('Gentle rain'), findsOneWidget);
  });

  testWidgets('backgrounding stops ambient audio', (tester) async {
    var stopCalls = 0;

    await tester.pumpWidget(
      _app(
        QuietCornerScreen(
          soundPlayOverride: (_) async {},
          soundStopOverride: () async {
            stopCalls++;
          },
        ),
      ),
    );

    await tester.tap(find.text('Ocean waves'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(stopCalls, 1);
  });

  testWidgets('disposing Quiet Corner stops ambient audio', (tester) async {
    var stopCalls = 0;

    await tester.pumpWidget(
      _app(
        QuietCornerScreen(
          soundPlayOverride: (_) async {},
          soundStopOverride: () async {
            stopCalls++;
          },
        ),
      ),
    );
    await tester.tap(find.text('Forest breeze'));
    await tester.pump();

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();
    expect(stopCalls, 1);
  });

  testWidgets('Quiet Corner renders in light and dark themes', (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        _app(const QuietCornerScreen(), brightness: brightness),
      );
      expect(find.text('Quiet Corner'), findsOneWidget);
      expect(find.text('Gentle rain'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}

Widget _app(Widget home, {Brightness brightness = Brightness.light}) {
  final theme = brightness == Brightness.light
      ? AppTheme.lightTheme
      : AppTheme.darkTheme;
  return MaterialApp(theme: theme, home: home);
}
