import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mindfulspace_app/screens/journal_screen.dart';
import 'package:mindfulspace_app/services/journal_service.dart';

void main() {
  testWidgets('load failure is not presented as an empty journal and retries', (
    tester,
  ) async {
    final originalDebugPrint = debugPrint;
    final debugMessages = <String>[];
    debugPrint = (message, {wrapWidth}) {
      if (message != null) debugMessages.add(message);
    };
    try {
      _setLargeViewport(tester);
      var loadAttempts = 0;
      final service = _FakeJournalService(
        load: () async {
          loadAttempts++;
          if (loadAttempts == 1) {
            throw Exception('private server detail');
          }
          return [];
        },
      );

      await tester.pumpWidget(_journalApp(service));
      await tester.pumpAndSettle();

      expect(find.text("We couldn't load your reflections"), findsOneWidget);
      expect(find.text('Your reflections will appear here.'), findsNothing);
      expect(find.textContaining('private server detail'), findsNothing);
      expect(debugMessages.join('\n'), contains('Journal loading failed ('));
      expect(
        debugMessages.join('\n'),
        isNot(contains('private server detail')),
      );

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(loadAttempts, 2);
      expect(find.text('Your reflections will appear here.'), findsOneWidget);
    } finally {
      debugPrint = originalDebugPrint;
    }
  });

  testWidgets('failed save preserves the unsaved reflection', (tester) async {
    _setLargeViewport(tester);
    final service = _FakeJournalService(
      load: () async => [],
      save: (text, mood) async {
        throw Exception('private server detail');
      },
    );

    await tester.pumpWidget(_journalApp(service));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A private reflection');
    await tester.tap(find.text('Save Reflection'));
    await tester.pumpAndSettle();

    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.controller!.text, 'A private reflection');
    expect(
      find.text(
        'Journal save could not be confirmed. Retry the same draft to avoid a duplicate.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('private server detail'), findsNothing);
  });

  testWidgets(
    'ambiguous save keeps the same request ID and timestamp on retry',
    (tester) async {
      _setLargeViewport(tester);
      var attempts = 0;
      final service = _FakeJournalService(
        load: () async => [],
        save: (_, _) async {
          if (++attempts == 1) throw TimeoutException('synthetic transport');
        },
      );
      await tester.pumpWidget(_journalApp(service));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Synthetic reflection');
      await tester.tap(find.text('Save Reflection'));
      await tester.pumpAndSettle();
      expect(service.submissions, hasLength(1));
      await tester.tap(find.text('Save Reflection'));
      await tester.pumpAndSettle();
      expect(service.submissions, hasLength(2));
      expect(
        identical(service.submissions.first, service.submissions.last),
        isTrue,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    },
  );

  testWidgets(
    'successful save with failed refresh keeps prior entries and reports both outcomes',
    (tester) async {
      _setLargeViewport(tester);
      var loadAttempts = 0;
      final service = _FakeJournalService(
        load: () async {
          loadAttempts++;
          if (loadAttempts == 1) {
            return [_entry(1, 'Previously loaded reflection')];
          }
          throw Exception('private server detail');
        },
      );

      await tester.pumpWidget(_journalApp(service));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'A new reflection');
      await tester.tap(find.text('Save Reflection'));
      await tester.pumpAndSettle();

      expect(find.text('Previously loaded reflection'), findsOneWidget);
      expect(find.text('1 entry'), findsOneWidget);
      expect(find.textContaining('reflection was saved'), findsOneWidget);
      expect(find.text("We couldn't load your reflections"), findsOneWidget);
      expect(find.textContaining('private server detail'), findsNothing);
    },
  );

  testWidgets('leaving with a draft requires keep or discard confirmation', (
    tester,
  ) async {
    _setLargeViewport(tester);
    final service = _FakeJournalService(load: () async => []);
    final darkTheme = ThemeData(
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => JournalScreen(journalService: service),
                    ),
                  );
                },
                child: const Text('Open journal'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open journal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Unfinished reflection');
    await tester.pump();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Leave without saving?'), findsOneWidget);
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, darkTheme.colorScheme.surface);

    await tester.tap(find.text('Keep writing'));
    await tester.pumpAndSettle();
    expect(find.text('Unfinished reflection'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard draft'));
    await tester.pumpAndSettle();

    expect(find.text('Open journal'), findsOneWidget);
    expect(find.byType(JournalScreen), findsNothing);
  });

  testWidgets('journal deletion remains confirmation-gated', (tester) async {
    _setLargeViewport(tester);
    var deleteAttempts = 0;
    final service = _FakeJournalService(
      load: () async => [_entry(1, 'Keep this reflection')],
      delete: (id) async {
        expect(id, 1);
        deleteAttempts++;
      },
    );

    await tester.pumpWidget(_journalApp(service));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete journal entry'));
    await tester.pumpAndSettle();
    expect(find.text('Delete reflection?'), findsOneWidget);

    await tester.tap(find.text('Keep reflection'));
    await tester.pumpAndSettle();
    expect(deleteAttempts, 0);
    expect(find.text('Keep this reflection'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete journal entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete reflection'));
    await tester.pumpAndSettle();

    expect(deleteAttempts, 1);
    expect(find.text('Keep this reflection'), findsNothing);
  });

  testWidgets('rapid save taps submit only once while a save is pending', (
    tester,
  ) async {
    _setLargeViewport(tester);
    final saveCompleter = Completer<void>();
    var saveAttempts = 0;
    final service = _FakeJournalService(
      load: () async => [],
      save: (text, mood) {
        saveAttempts++;
        return saveCompleter.future;
      },
    );

    await tester.pumpWidget(_journalApp(service));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'One reflection');
    await tester.tap(find.text('Save Reflection'));
    await tester.pump();
    await tester.tap(find.text('Saving...'));
    await tester.pump();

    expect(saveAttempts, 1);
    saveCompleter.complete();
    await tester.pumpAndSettle();
  });
}

Widget _journalApp(JournalService service) {
  return MaterialApp(home: JournalScreen(journalService: service));
}

void _setLargeViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Map<String, dynamic> _entry(int id, String content) {
  return {
    'id': id,
    'content': content,
    'mood': '😊 Happy',
    'created_at': DateTime.utc(2026, 11, 29).toIso8601String(),
  };
}

class _FakeJournalService implements JournalService {
  final Future<List<Map<String, dynamic>>> Function() load;
  final Future<void> Function(String text, String mood) save;
  final Future<void> Function(int id) delete;

  _FakeJournalService({
    required this.load,
    Future<void> Function(String text, String mood)? save,
    Future<void> Function(int id)? delete,
  }) : save = save ?? ((text, mood) async {}),
       delete = delete ?? ((id) async {});

  @override
  SupabaseClient get supabase => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getEntries() => load();

  final submissions = <JournalSubmission>[];

  @override
  Future<void> addEntry(JournalSubmission submission) {
    submissions.add(submission);
    return save(submission.content, submission.mood);
  }

  @override
  Future<void> deleteEntry(int id) => delete(id);
}
