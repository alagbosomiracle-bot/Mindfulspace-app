import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/models/garden_stage.dart';
import 'package:mindfulspace_app/services/garden_service.dart';
import 'package:mindfulspace_app/theme/app_theme.dart';
import 'package:mindfulspace_app/widgets/growth_garden_card.dart';

void main() {
  test('growth stages retain existing threshold boundaries', () {
    expect(calculateGardenStage(0), GardenStage.seed);
    expect(calculateGardenStage(1), GardenStage.sprout);
    expect(calculateGardenStage(6), GardenStage.sprout);
    expect(calculateGardenStage(7), GardenStage.sapling);
    expect(calculateGardenStage(14), GardenStage.sapling);
    expect(calculateGardenStage(15), GardenStage.tree);
    expect(calculateGardenStage(24), GardenStage.tree);
    expect(calculateGardenStage(25), GardenStage.blossom);
  });

  testWidgets('initial stage and confirmed progress render accurately', (
    tester,
  ) async {
    final service = _FakeGardenService(ownerUserId: 'test-user', count: 7);
    await tester.pumpWidget(
      _app(GrowthGardenCard(userId: 'test-user', gardenService: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Growing Sapling'), findsOneWidget);
    expect(find.text('7 / 15 entries to become a strong tree'), findsOneWidget);
  });

  testWidgets('loading and failed requests remain truthful', (tester) async {
    final completer = Completer<int>();
    final service = _FakeGardenService(
      ownerUserId: 'test-user',
      countLoader: () => completer.future,
    );
    await tester.pumpWidget(
      _app(GrowthGardenCard(userId: 'test-user', gardenService: service)),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Loading growth garden'), findsOneWidget);
    completer.completeError(Exception('private server detail'));
    await tester.pumpAndSettle();

    expect(
      find.text('Your growth garden could not be loaded.'),
      findsOneWidget,
    );
    expect(find.textContaining('private server detail'), findsNothing);
    expect(find.textContaining('0 /'), findsNothing);

    service.nextCount = 3;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Fresh Sprout'), findsOneWidget);
  });

  testWidgets('account switching clears progress and stale loads are ignored', (
    tester,
  ) async {
    final oldLoad = Completer<int>();
    final oldService = _FakeGardenService(
      ownerUserId: 'test-user',
      countLoader: () => oldLoad.future,
    );
    await tester.pumpWidget(
      _app(GrowthGardenCard(userId: 'test-user', gardenService: oldService)),
    );
    await tester.pump();

    final newService = _FakeGardenService(ownerUserId: 'other-user', count: 25);
    await tester.pumpWidget(
      _app(GrowthGardenCard(userId: 'other-user', gardenService: newService)),
    );
    await tester.pumpAndSettle();
    oldLoad.complete(3);
    await tester.pumpAndSettle();

    expect(find.text('Blooming Garden'), findsOneWidget);
    expect(find.textContaining('test-user'), findsNothing);
  });

  testWidgets('Growth Garden renders in light and dark themes accessibly', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        _app(
          GrowthGardenCard(
            userId: 'test-user',
            gardenService: _FakeGardenService(
              ownerUserId: 'test-user',
              count: 15,
            ),
          ),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Strong Tree'), findsOneWidget);
      expect(find.text('YOUR GROWTH JOURNEY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('reduced motion still presents deterministic garden content', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        GrowthGardenCard(
          userId: 'test-user',
          gardenService: _FakeGardenService(
            ownerUserId: 'test-user',
            count: 24,
          ),
        ),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Strong Tree'), findsOneWidget);
    expect(find.text('24 / 25 entries to bloom'), findsOneWidget);
  });
}

Widget _app(
  Widget home, {
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
}) {
  final theme = brightness == Brightness.light
      ? AppTheme.lightTheme
      : AppTheme.darkTheme;
  return MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(theme: theme, home: home),
  );
}

class _FakeGardenService implements GardenService {
  _FakeGardenService({
    required this.ownerUserId,
    this.count = 0,
    this.countLoader,
  }) : activeUser = ownerUserId;

  @override
  final String ownerUserId;
  String activeUser;
  int count;
  int? nextCount;
  final Future<int> Function()? countLoader;
  final StreamController<String?> _authChanges =
      StreamController<String?>.broadcast();

  @override
  String? get activeUserId => activeUser;

  @override
  Stream<String?> get authUserChanges => _authChanges.stream;

  @override
  Future<int> getJournalCount() async {
    if (nextCount != null) return nextCount!;
    if (countLoader != null) return countLoader!();
    return count;
  }

  @override
  Future<GardenStage> getGardenStage() async =>
      calculateGardenStage(await getJournalCount());

  void dispose() {
    _authChanges.close();
  }
}
