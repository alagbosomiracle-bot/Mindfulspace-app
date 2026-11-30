import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/hope_notes_screen.dart';
import 'package:mindfulspace_app/screens/letters_screen.dart';

void main() {
  testWidgets('hope note does not claim to save unsupported content', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HopeNotesScreen()));
    await tester.tap(find.text('Save Hope Note'));
    await tester.pumpAndSettle();

    expect(find.text('Hope Note saved.'), findsNothing);
    expect(
      find.text(
        'This feature is not available yet. Your note has not been saved.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('future letter does not claim to save unsupported content', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LettersScreen()));
    await tester.tap(find.text('Save Letter'));
    await tester.pumpAndSettle();

    expect(find.text('Letter saved successfully.'), findsNothing);
    expect(
      find.text(
        'This feature is not available yet. Your letter has not been saved.',
      ),
      findsOneWidget,
    );
  });
}
