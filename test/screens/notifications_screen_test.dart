import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/screens/notifications_screen.dart';
import 'package:mindfulspace_app/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();

  testWidgets(
    'Notifications screen renders in light and dark with enlarged text',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final brightness in [Brightness.light, Brightness.dark]) {
        final service = DailyReminderService(
          notificationGateway: _FakeNotificationGateway(),
          timezoneGateway: _FakeTimezoneGateway(),
          now: () => DateTime(2026, 12, 4, 19),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: NotificationsScreen(
              userId: 'test-user',
              reminderService: service,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Daily reminder'), 300);

        expect(find.text('A little moment for you'), findsNothing);
        expect(find.text('Daily reminder'), findsOneWidget);
        expect(find.text('Reminder time'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
}

class _FakeNotificationGateway implements ReminderNotificationGateway {
  @override
  Future<void> initialize() async {}

  @override
  Future<bool> areNotificationsEnabled() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> scheduleDaily({
    required int id,
    required tz.TZDateTime scheduledDate,
  }) async => true;

  @override
  Future<bool> cancel(int id) async => true;

  @override
  Future<bool> cancelAll() async => true;

  @override
  Future<bool> hasPending(int id) async => false;
}

class _FakeTimezoneGateway implements ReminderTimezoneGateway {
  @override
  Future<String> getTimezoneIdentifier() async => 'America/New_York';

  @override
  tz.Location resolveLocation(String identifier) => tz.getLocation(identifier);
}
