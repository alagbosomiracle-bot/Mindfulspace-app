import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/controllers/affirmation_controller.dart';
import 'package:mindfulspace_app/data/affirmations.dart';
import 'package:mindfulspace_app/screens/affirmation_screen.dart';
import 'package:mindfulspace_app/services/affirmation_service.dart';
import 'package:mindfulspace_app/widgets/affirmation_card.dart';

void main() {
  test('requesting another affirmation avoids immediate repetition', () async {
    final controller = AffirmationController(
      service: _FakeAffirmationService(),
      random: Random(1),
    );
    await controller.loadFavorites();
    final previous = controller.currentAffirmation;

    controller.nextAffirmation();

    expect(affirmations, contains(controller.currentAffirmation));
    expect(controller.currentAffirmation, isNot(previous));
    controller.dispose();
  });

  test('favorites persist across controller instances', () async {
    final service = _FakeAffirmationService();
    final first = AffirmationController(service: service);
    await first.loadFavorites();
    final favorite = first.currentAffirmation;

    expect(await first.toggleFavorite(), isTrue);
    first.dispose();

    final restarted = AffirmationController(service: service);
    await restarted.loadFavorites();
    expect(restarted.favorites, contains(favorite));
    restarted.dispose();
  });

  test('failed favorite updates preserve state and allow retry', () async {
    var shouldFail = true;
    final service = _FakeAffirmationService(
      onAdd: (_) async {
        if (shouldFail) throw Exception('private database detail');
      },
    );
    final controller = AffirmationController(service: service);
    await controller.loadFavorites();

    final favorite = controller.currentAffirmation;
    expect(await controller.toggleFavorite(), isFalse);
    expect(controller.favorites, isNot(contains(favorite)));
    expect(controller.errorMessage, contains('Unable to add'));

    shouldFail = false;
    expect(await controller.toggleFavorite(), isTrue);
    expect(controller.favorites, contains(favorite));
    controller.dispose();
  });

  test(
    'failed removal keeps the favorite available for another attempt',
    () async {
      final service = _FakeAffirmationService(
        onRemove: (_) async => throw Exception('private database detail'),
      )..favorites.add(affirmations.first);
      final controller = AffirmationController(service: service);
      await controller.loadFavorites();

      expect(await controller.toggleFavorite(), isFalse);
      expect(controller.favorites, contains(affirmations.first));
      expect(controller.errorMessage, contains('Unable to remove'));
      controller.dispose();
    },
  );

  test('overlapping favorite operations are blocked', () async {
    final completer = Completer<void>();
    var addCalls = 0;
    final service = _FakeAffirmationService(
      onAdd: (_) {
        addCalls++;
        return completer.future;
      },
    );
    final controller = AffirmationController(service: service);
    await controller.loadFavorites();

    final first = controller.toggleFavorite();
    final second = await controller.toggleFavorite();

    expect(second, isFalse);
    expect(addCalls, 1);
    completer.complete();
    expect(await first, isTrue);
    controller.dispose();
  });

  test('stale favorite loads are discarded after account switching', () async {
    final completer = Completer<List<String>>();
    final service = _FakeAffirmationService(onLoad: () => completer.future);
    final controller = AffirmationController(service: service);

    service.activeUser = 'another-user';
    completer.complete([affirmations.first]);
    await controller.loadFavorites();

    expect(controller.favorites, isEmpty);
    expect(controller.hasLoadError, isTrue);
    expect(controller.errorMessage, contains('account changed'));
    controller.dispose();
  });

  testWidgets(
    'favorites can be removed in place and sharing is affirmation-only',
    (tester) async {
      final service = _FakeAffirmationService();
      service.favorites.add(affirmations.first);
      final controller = AffirmationController(service: service);
      final sharedValues = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: AffirmationScreen(
            controller: controller,
            onShare: (text) async => sharedValues.add(text),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(affirmations.first), findsWidgets);
      await tester.ensureVisible(find.byTooltip('Remove from favorites'));
      await tester.tap(find.byTooltip('Remove from favorites'));
      await tester.pumpAndSettle();

      expect(service.favorites, isEmpty);
      expect(find.text('Removed from favorites.'), findsOneWidget);

      await tester.ensureVisible(find.text('Share'));
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(sharedValues, [controller.currentAffirmation]);
      expect(sharedValues.single, isNot(contains('user')));

      controller.dispose();
    },
  );

  testWidgets('favorites load error can be retried', (tester) async {
    var attempts = 0;
    final service = _FakeAffirmationService(
      onLoad: () async {
        attempts++;
        if (attempts == 1) throw Exception('private database detail');
        return [];
      },
    );
    final controller = AffirmationController(service: service);

    await tester.pumpWidget(
      MaterialApp(home: AffirmationScreen(controller: controller)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Favorites could not be loaded.'), findsOneWidget);
    expect(find.textContaining('private database detail'), findsNothing);
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('No favorite affirmations yet.'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('affirmation card remains legible in both themes', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final controller = AffirmationController(
        service: _FakeAffirmationService(),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: AffirmationScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(affirmations.first), findsOneWidget);
      expect(tester.takeException(), isNull);
      controller.dispose();
    }
  });

  testWidgets('affirmation actions adapt to enlarged text and reduced motion', (
    tester,
  ) async {
    final controller = AffirmationController(
      service: _FakeAffirmationService(),
    );
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: AffirmationScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Favorite'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(ElevatedButton).first).width,
      greaterThanOrEqualTo(250),
    );
    expect(
      tester.getSize(find.byType(OutlinedButton)).width,
      greaterThanOrEqualTo(250),
    );
    expect(find.byType(Animate), findsNothing);
    expect(tester.takeException(), isNull);

    controller.dispose();
  });

  testWidgets('affirmation entrance animation remains when motion is allowed', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AffirmationCard(text: 'I can take this one moment at a time.'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Animate), findsOneWidget);
  });
}

class _FakeAffirmationService implements AffirmationService {
  final Future<List<String>> Function()? onLoad;
  final Future<void> Function(String affirmation)? onAdd;
  final Future<void> Function(String affirmation)? onRemove;
  final Set<String> favorites = {};
  String activeUser = 'test-user';

  _FakeAffirmationService({this.onLoad, this.onAdd, this.onRemove});

  @override
  String? get activeUserId => activeUser;

  @override
  String? get ownerUserId => 'test-user';

  @override
  Future<List<String>> getFavorites() async =>
      onLoad?.call() ?? favorites.toList();

  @override
  Future<void> addFavorite(String affirmation) async {
    if (onAdd != null) {
      await onAdd!(affirmation);
    }
    favorites.add(affirmation);
  }

  @override
  Future<void> removeFavorite(String affirmation) async {
    await onRemove?.call(affirmation);
    favorites.remove(affirmation);
  }
}
