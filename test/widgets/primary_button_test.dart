import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/theme/app_theme.dart';
import 'package:mindfulspace_app/widgets/primary_button.dart';

void main() {
  testWidgets('button colors meet contrast in both app themes', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      for (final premium in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Center(
                child: PrimaryButton(
                  text: 'Save reflection',
                  onPressed: () {},
                  premium: premium,
                ),
              ),
            ),
          ),
        );

        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        final background = button.style?.backgroundColor?.resolve({});
        final foreground = button.style?.foregroundColor?.resolve({});
        expect(background, isNotNull);
        expect(foreground, isNotNull);
        expect(
          _contrastRatio(foreground!, background!),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  testWidgets('button wraps enlarged labels and honors the disabled state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: PrimaryButton(text: 'Save your reflection', onPressed: null),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
    expect(tester.getSize(find.byType(ElevatedButton)).height, greaterThan(54));
    final colors = AppTheme.lightTheme.colorScheme;
    expect(
      button.style?.backgroundColor?.resolve({WidgetState.disabled}),
      colors.surfaceContainerHighest,
    );
    await tester.tap(find.byType(ElevatedButton));
    expect(tester.takeException(), isNull);
  });
}

double _contrastRatio(Color foreground, Color background) {
  final foregroundLuminance = foreground.computeLuminance();
  final backgroundLuminance = background.computeLuminance();
  final lighter = foregroundLuminance > backgroundLuminance
      ? foregroundLuminance
      : backgroundLuminance;
  final darker = foregroundLuminance > backgroundLuminance
      ? backgroundLuminance
      : foregroundLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
