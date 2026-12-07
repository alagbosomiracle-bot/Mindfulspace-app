import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/models/gratitude_entry.dart';
import 'package:mindfulspace_app/screens/gratitude_screen.dart';
import 'package:mindfulspace_app/services/gratitude_service.dart';

void main() {
  testWidgets('blank gratitude is rejected without a save request', (
    tester,
  ) async {
    final service = _MemoryGratitudeService();
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);

    await tester.enterText(find.byType(TextField), ' \n\t ');
    await tester.tap(find.text('Save my gratitude'));
    await tester.pumpAndSettle();

    expect(service.saveCalls, isEmpty);
    expect(
      find.text('Write a little, or leave this moment for later.'),
      findsOneWidget,
    );
  });

  testWidgets('successful save refreshes history and reports success', (
    tester,
  ) async {
    final service = _MemoryGratitudeService();
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);
    await tester.enterText(
      find.byType(TextField),
      'A quiet moment in the garden',
    );

    await tester.tap(find.text('Save my gratitude'));
    await tester.pumpAndSettle();

    expect(service.saveCalls, hasLength(1));
    expect(service.saveCalls.single.content, 'A quiet moment in the garden');
    expect(service.entries, hasLength(1));
    expect(find.text('A quiet moment in the garden'), findsOneWidget);
    expect(find.text('Your gratitude has been saved.'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('rapid taps do not overlap an in-flight save', (tester) async {
    final saveCompleter = Completer<void>();
    late _MemoryGratitudeService service;
    service = _MemoryGratitudeService(
      save: (content, requestId) => saveCompleter.future.then((_) {
        _servicePersist(service, content, requestId);
      }),
    );
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);
    await tester.enterText(find.byType(TextField), 'A kind conversation');

    await tester.tap(find.text('Save my gratitude'));
    await tester.pump();
    await tester.tap(find.text('Saving...'));
    await tester.pump();

    expect(service.saveCalls, hasLength(1));

    saveCompleter.complete();
    await tester.pumpAndSettle();
    expect(service.entries, hasLength(1));
  });

  testWidgets(
    'failed save keeps the draft and retries with the same request ID',
    (tester) async {
      late _MemoryGratitudeService service;
      var attempt = 0;
      service = _MemoryGratitudeService(
        save: (content, requestId) async {
          if (attempt++ == 0) throw Exception('private server detail');
          _servicePersist(service, content, requestId);
        },
      );
      addTearDown(service.dispose);
      await _pumpScreen(tester, service);
      await tester.enterText(find.byType(TextField), 'A restful evening');

      await tester.tap(find.text('Save my gratitude'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'A restful evening',
      );
      expect(find.textContaining('private server detail'), findsNothing);
      expect(
        find.text(
          'We could not confirm the save. Your text is safe; please retry.',
        ),
        findsOneWidget,
      );
      expect(service.saveCalls, hasLength(1));

      await tester.tap(find.text('Retry save'));
      await tester.pumpAndSettle();

      expect(service.saveCalls, hasLength(2));
      expect(
        service.saveCalls[0].clientRequestId,
        service.saveCalls[1].clientRequestId,
      );
      expect(service.entries, hasLength(1));
    },
  );

  testWidgets('ambiguous save retry reconciles one matching entry', (
    tester,
  ) async {
    late _MemoryGratitudeService service;
    var attempt = 0;
    service = _MemoryGratitudeService(
      save: (content, requestId) async {
        if (attempt++ == 0) {
          _servicePersist(service, content, requestId);
          throw Exception('response lost after server insert');
        }
        final existing = service.entries.where(
          (entry) => entry.clientRequestId == requestId,
        );
        if (existing.isEmpty) _servicePersist(service, content, requestId);
      },
    );
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);
    await tester.enterText(find.byType(TextField), 'A friend checked in');

    await tester.tap(find.text('Save my gratitude'));
    await tester.pumpAndSettle();
    expect(service.entries, hasLength(1));
    expect(find.textContaining('could not confirm the save'), findsOneWidget);

    await tester.tap(find.text('Retry save'));
    await tester.pumpAndSettle();

    expect(service.entries, hasLength(1));
    expect(
      service.saveCalls[0].clientRequestId,
      service.saveCalls[1].clientRequestId,
    );
    expect(find.text('Your gratitude has been saved.'), findsOneWidget);
  });

  testWidgets('an edited draft survives an unresolved save and gets a new ID', (
    tester,
  ) async {
    final firstAttempt = Completer<void>();
    late _MemoryGratitudeService service;
    var attempt = 0;
    service = _MemoryGratitudeService(
      save: (content, requestId) {
        if (attempt++ == 0) {
          return firstAttempt.future.then((_) {
            _servicePersist(service, content, requestId);
          });
        }
        _servicePersist(service, content, requestId);
        return Future<void>.value();
      },
    );
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);
    await tester.enterText(find.byType(TextField), 'The first submitted note');

    await tester.tap(find.text('Save my gratitude'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'A newer draft');
    firstAttempt.complete();
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'A newer draft',
    );
    expect(service.saveCalls.first.content, 'The first submitted note');
    expect(
      find.text('Your entry was saved. Your newer draft is still here.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Save my gratitude'));
    await tester.pumpAndSettle();

    expect(service.saveCalls, hasLength(2));
    expect(
      service.saveCalls[0].clientRequestId,
      isNot(service.saveCalls[1].clientRequestId),
    );
    expect(service.entries, hasLength(2));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('history shows loading, empty, error, and retry states', (
    tester,
  ) async {
    final initialLoad = Completer<List<GratitudeEntry>>();
    var attempts = 0;
    final service = _MemoryGratitudeService(
      load: () async {
        if (attempts++ == 0) return initialLoad.future;
        return [];
      },
    );
    addTearDown(service.dispose);

    await tester.pumpWidget(
      _app(
        GratitudeScreen(userId: service.ownerUserId, gratitudeService: service),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    initialLoad.completeError(Exception('private history detail'));
    await tester.pumpAndSettle();

    expect(
      find.text("We couldn't load your gratitude entries."),
      findsOneWidget,
    );
    expect(find.textContaining('private history detail'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('No moments saved yet.'), findsOneWidget);
  });

  testWidgets('history is displayed newest first with timestamp presentation', (
    tester,
  ) async {
    final service = _MemoryGratitudeService(
      entries: [
        _entry(
          'older-entry',
          'An earlier moment',
          DateTime.utc(2026, 12, 1, 8),
        ),
        _entry('newer-entry', 'A recent moment', DateTime.utc(2026, 12, 2, 8)),
      ],
    );
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);

    final recentY = tester.getTopLeft(find.text('A recent moment')).dy;
    final earlierY = tester.getTopLeft(find.text('An earlier moment')).dy;
    expect(recentY, lessThan(earlierY));
    expect(find.textContaining('Dec 2, 2026'), findsOneWidget);
  });

  testWidgets('confirmed deletion removes the entry only after success', (
    tester,
  ) async {
    final service = _MemoryGratitudeService(
      entries: [_entry('entry-to-delete', 'A warm cup of tea')],
    );
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);

    await tester.tap(find.byTooltip('Delete gratitude entry'));
    await tester.pumpAndSettle();
    expect(find.text('Remove this moment?'), findsOneWidget);
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(service.deleteCalls, isEmpty);
    expect(service.entries, hasLength(1));

    await tester.tap(find.byTooltip('Delete gratitude entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete entry'));
    await tester.pumpAndSettle();

    expect(service.deleteCalls, ['entry-to-delete']);
    expect(service.entries, isEmpty);
    expect(find.text('Gratitude entry deleted.'), findsOneWidget);
  });

  testWidgets('failed deletion keeps the entry and never reports success', (
    tester,
  ) async {
    final service = _MemoryGratitudeService(
      entries: [_entry('entry-to-keep', 'A quiet morning')],
      delete: (_) async => throw Exception('private database detail'),
    );
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);

    await tester.tap(find.byTooltip('Delete gratitude entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete entry'));
    await tester.pumpAndSettle();

    expect(service.entries, hasLength(1));
    expect(find.text('A quiet morning'), findsOneWidget);
    expect(find.text('Gratitude entry deleted.'), findsNothing);
    expect(find.textContaining('private database detail'), findsNothing);
    expect(find.textContaining('could not confirm deletion'), findsOneWidget);
  });

  testWidgets('account switching clears cached entries and pending drafts', (
    tester,
  ) async {
    final service = _MemoryGratitudeService(
      entries: [_entry('private-entry', 'Account A private note')],
    );
    addTearDown(service.dispose);
    await _pumpScreen(tester, service);
    await tester.enterText(find.byType(TextField), 'Account A unsaved draft');

    service.switchAccount('account-b');
    await tester.pumpAndSettle();

    expect(find.text('Account A private note'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    expect(
      find.text('Your account changed. Reopen Gratitude to view its entries.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'stale history results do not appear after widget account change',
    (tester) async {
      final oldLoad = Completer<List<GratitudeEntry>>();
      final oldService = _MemoryGratitudeService(
        load: () => oldLoad.future,
        ownerUserId: 'account-a',
      );
      final newService = _MemoryGratitudeService(
        entries: [_entry('b-entry', 'Account B moment')],
        ownerUserId: 'account-b',
      );
      addTearDown(oldService.dispose);
      addTearDown(newService.dispose);

      await tester.pumpWidget(
        _app(
          GratitudeScreen(userId: 'account-a', gratitudeService: oldService),
        ),
      );
      await tester.pump();

      await tester.pumpWidget(
        _app(
          GratitudeScreen(userId: 'account-b', gratitudeService: newService),
        ),
      );
      await tester.pumpAndSettle();
      oldLoad.complete([_entry('a-entry', 'Account A moment')]);
      await tester.pumpAndSettle();

      expect(find.text('Account B moment'), findsOneWidget);
      expect(find.text('Account A moment'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('disposing during a history load is safe', (tester) async {
    final load = Completer<List<GratitudeEntry>>();
    final service = _MemoryGratitudeService(load: () => load.future);
    addTearDown(service.dispose);

    await tester.pumpWidget(
      _app(
        GratitudeScreen(userId: service.ownerUserId, gratitudeService: service),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(_app(const SizedBox()));
    load.complete([_entry('late-entry', 'Late result')]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Gratitude screen renders in light and dark themes', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final service = _MemoryGratitudeService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        _app(
          GratitudeScreen(
            userId: service.ownerUserId,
            gratitudeService: service,
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('A little gratitude.'), findsOneWidget);
      expect(find.text('Save my gratitude'), findsOneWidget);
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

Future<void> _pumpScreen(
  WidgetTester tester,
  _MemoryGratitudeService service,
) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    _app(
      GratitudeScreen(userId: service.ownerUserId, gratitudeService: service),
    ),
  );
  await tester.pumpAndSettle();
}

GratitudeEntry _entry(String id, String content, [DateTime? createdAt]) {
  return GratitudeEntry(
    id: id,
    content: content,
    createdAt: createdAt ?? DateTime.utc(2026, 12, 2, 8),
    clientRequestId: 'c2c302ef-1903-4f69-87f2-4c468a10a492',
  );
}

void _servicePersist(
  _MemoryGratitudeService service,
  String content,
  String requestId,
) {
  final existing = service.entries.where(
    (entry) => entry.clientRequestId == requestId,
  );
  if (existing.isNotEmpty) {
    if (existing.single.content != content) {
      throw const GratitudeRequestIdConflictException();
    }
    return;
  }
  service.entries.insert(
    0,
    GratitudeEntry(
      id: 'gratitude-${service.entries.length + 1}',
      content: content,
      createdAt: DateTime.utc(2026, 12, 2, 8),
      clientRequestId: requestId,
    ),
  );
}

typedef _SaveHandler = Future<void> Function(String content, String requestId);
typedef _DeleteHandler = Future<void> Function(String id);
typedef _LoadHandler = Future<List<GratitudeEntry>> Function();

class _SaveCall {
  const _SaveCall(this.content, this.clientRequestId);

  final String content;
  final String clientRequestId;
}

class _MemoryGratitudeService implements GratitudeService {
  _MemoryGratitudeService({
    this.ownerUserId = 'test-user',
    List<GratitudeEntry> entries = const [],
    _LoadHandler? load,
    _SaveHandler? save,
    _DeleteHandler? delete,
  }) : activeUser = ownerUserId,
       entries = List.of(entries),
       _load = load,
       _save = save,
       _delete = delete;

  @override
  final String ownerUserId;
  String activeUser;
  final List<GratitudeEntry> entries;
  final _LoadHandler? _load;
  final _SaveHandler? _save;
  final _DeleteHandler? _delete;
  final StreamController<String?> _authChanges =
      StreamController<String?>.broadcast();
  final List<_SaveCall> saveCalls = [];
  final List<String> deleteCalls = [];
  int _requestCounter = 0;

  @override
  String? get activeUserId => activeUser;

  @override
  Stream<String?> get authUserChanges => _authChanges.stream;

  @override
  String createClientRequestId() {
    _requestCounter++;
    return '00000000-0000-4000-8000-'
        '${_requestCounter.toRadixString(16).padLeft(12, '0')}';
  }

  @override
  Future<List<GratitudeEntry>> getEntries() async =>
      List.of(await _load?.call() ?? entries);

  @override
  Future<void> saveEntry({
    required String content,
    required String clientRequestId,
  }) async {
    saveCalls.add(_SaveCall(content, clientRequestId));
    if (_save != null) {
      await _save(content, clientRequestId);
    } else {
      _servicePersist(this, content, clientRequestId);
    }
  }

  @override
  Future<void> deleteEntry(String id) async {
    deleteCalls.add(id);
    if (_delete != null) {
      await _delete(id);
      return;
    }
    final index = entries.indexWhere((entry) => entry.id == id);
    if (index < 0) throw const GratitudeEntryNotFoundException();
    entries.removeAt(index);
  }

  void switchAccount(String userId) {
    activeUser = userId;
    _authChanges.add(userId);
  }

  Future<void> dispose() => _authChanges.close();
}
