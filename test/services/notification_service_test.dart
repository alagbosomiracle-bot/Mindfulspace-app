import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('signed-out startup reports unconfirmed cancellation', () async {
    final gateway = _FakeNotificationGateway(cancelSuccess: false)
      ..pending = true;
    final service = DailyReminderService(notificationGateway: gateway);
    service.setActiveAccount(null);
    await expectLater(service.reconcileAccount(null), throwsStateError);
    expect(gateway.cancelCalls, 1);
    expect(gateway.pending, isTrue);
  });

  test('in-flight old account scheduling is cleared after switching', () async {
    final gateway = _DelayedNotificationGateway();
    final service = DailyReminderService(
      notificationGateway: gateway,
      timezoneGateway: _FakeTimezoneGateway(
        timezoneIdentifier: 'America/New_York',
      ),
    )..setActiveAccount('account-a');
    final oldEnable = service.enable(userId: 'account-a');
    await gateway.started.future;
    service.setActiveAccount('account-b');
    final reconciled = service.reconcileAccount('account-b');
    gateway.release.complete();
    expect((await oldEnable).scheduled, isFalse);
    await reconciled;
    expect(gateway.pending, isFalse);
    expect((await service.loadPreferences('account-b')).enabled, isFalse);
  });

  test('reminder is disabled by default and suggested time is 8 PM', () async {
    final notifications = _FakeNotificationGateway();
    final timezones = _FakeTimezoneGateway(
      timezoneIdentifier: 'America/New_York',
    );
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: timezones,
      now: () => DateTime(2026, 12, 4, 19),
    );

    final preferences = await service.loadPreferences('test-user');
    expect(preferences.enabled, isFalse);
    expect(preferences.hour, 20);
    expect(preferences.minute, 0);
  });

  test('permission denied never reports scheduling success', () async {
    final notifications = _FakeNotificationGateway(permission: false);
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: _FakeTimezoneGateway(
        timezoneIdentifier: 'America/New_York',
      ),
    );

    final status = await service.enable(userId: 'test-user');
    expect(status.permissionGranted, isFalse);
    expect(status.scheduled, isFalse);
    expect(status.enabled, isFalse);
    expect(status.message, contains('denied'));
  });

  test(
    'successful permission and scheduling persist enabled preference',
    () async {
      final notifications = _FakeNotificationGateway(permission: true);
      final service = DailyReminderService(
        notificationGateway: notifications,
        timezoneGateway: _FakeTimezoneGateway(
          timezoneIdentifier: 'America/New_York',
        ),
        now: () => DateTime(2026, 12, 4, 19),
      );

      final status = await service.enable(userId: 'test-user');
      expect(status.permissionGranted, isTrue);
      expect(status.scheduled, isTrue);
      expect(status.enabled, isTrue);
      expect(notifications.scheduleCalls, 1);

      final preferences = await service.loadPreferences('test-user');
      expect(preferences.enabled, isTrue);
    },
  );

  test('scheduling failure remains truthful and can be retried', () async {
    final notifications = _FakeNotificationGateway(
      permission: true,
      scheduleSuccess: false,
    );
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: _FakeTimezoneGateway(
        timezoneIdentifier: 'America/New_York',
      ),
    );

    final status = await service.enable(userId: 'test-user');
    expect(status.enabled, isFalse);
    expect(status.scheduled, isFalse);
    expect(status.message, contains('could not be scheduled'));
  });

  test('time change replaces one stable schedule', () async {
    final notifications = _FakeNotificationGateway(permission: true);
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: _FakeTimezoneGateway(
        timezoneIdentifier: 'America/New_York',
      ),
      now: () => DateTime(2026, 12, 4, 19),
    );

    await service.enable(userId: 'test-user');
    final status = await service.setTime(
      userId: 'test-user',
      hour: 21,
      minute: 30,
    );
    expect(status.scheduled, isTrue);
    expect(status.preferences.hour, 21);
    expect(status.preferences.minute, 30);
    expect(notifications.cancelCalls, 2);
    expect(notifications.scheduleCalls, 2);
  });

  test('disable cancels the stable schedule', () async {
    final notifications = _FakeNotificationGateway(permission: true);
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: _FakeTimezoneGateway(
        timezoneIdentifier: 'America/New_York',
      ),
    );

    await service.enable(userId: 'test-user');
    final status = await service.disable(userId: 'test-user');
    expect(status.enabled, isFalse);
    expect(status.scheduled, isFalse);
    expect(notifications.cancelCalls, 2);
  });

  test('timezone detection failure does not silently use UTC', () async {
    final notifications = _FakeNotificationGateway(permission: true);
    final timezones = _FakeTimezoneGateway(timezoneError: true);
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: timezones,
    );

    final status = await service.enable(userId: 'test-user');
    expect(status.scheduled, isFalse);
    expect(status.message, contains('timezone'));
  });

  test('invalid timezone identifier is rejected', () async {
    final notifications = _FakeNotificationGateway(permission: true);
    final timezones = _FakeTimezoneGateway(
      timezoneIdentifier: 'Invalid/Timezone',
    );
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: timezones,
    );

    final status = await service.enable(userId: 'test-user');
    expect(status.scheduled, isFalse);
  });

  test('passed reminder time schedules the next local day', () {
    tz.initializeTimeZones();
    final location = tz.getLocation('America/New_York');
    final now = DateTime.utc(2026, 12, 5, 3, 0);
    final next = DailyReminderService.nextReminderDate(now, location, 20, 0);

    expect(next.day, 5);
    expect(next.hour, 20);
  });

  test('DST-aware next occurrence remains in local timezone', () {
    tz.initializeTimeZones();
    final location = tz.getLocation('America/New_York');
    final springNow = DateTime.utc(2026, 3, 8, 4, 0);
    final next = DailyReminderService.nextReminderDate(
      springNow,
      location,
      8,
      0,
    );
    expect(next.location.name, 'America/New_York');
    expect(next.hour, 8);
  });

  test('account switching never restores another account preference', () async {
    final notifications = _FakeNotificationGateway(permission: true);
    final service = DailyReminderService(
      notificationGateway: notifications,
      timezoneGateway: _FakeTimezoneGateway(
        timezoneIdentifier: 'America/New_York',
      ),
    );

    await service.enable(userId: 'account-a');
    await service.setTime(userId: 'account-b', hour: 19, minute: 30);

    final accountA = await service.loadPreferences('account-a');
    final accountB = await service.loadPreferences('account-b');
    expect(accountA.enabled, isTrue);
    expect(accountB.enabled, isFalse);
  });

  test(
    'sign-out cancellation and preference persistence remain truthful',
    () async {
      final notifications = _FakeNotificationGateway(
        permission: true,
        cancelSuccess: false,
      );
      final service = DailyReminderService(
        notificationGateway: notifications,
        timezoneGateway: _FakeTimezoneGateway(
          timezoneIdentifier: 'America/New_York',
        ),
      );

      expect(await service.cancelForSignOut('test-user'), isFalse);
    },
  );

  test(
    'rapid repeated enabling schedules only once per serialized operation',
    () async {
      final notifications = _FakeNotificationGateway(permission: true);
      final service = DailyReminderService(
        notificationGateway: notifications,
        timezoneGateway: _FakeTimezoneGateway(
          timezoneIdentifier: 'America/New_York',
        ),
      );

      await Future.wait([
        service.enable(userId: 'test-user'),
        service.enable(userId: 'test-user'),
      ]);
      expect(notifications.scheduleCalls, 2);
    },
  );
}

class _FakeNotificationGateway implements ReminderNotificationGateway {
  bool permission;
  bool scheduleSuccess;
  bool cancelSuccess;
  bool initialized = false;
  bool pending = false;
  int scheduleCalls = 0;
  int cancelCalls = 0;

  _FakeNotificationGateway({
    this.permission = false,
    this.scheduleSuccess = true,
    this.cancelSuccess = true,
  });

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<bool> areNotificationsEnabled() async => permission;

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<bool> scheduleDaily({
    required int id,
    required tz.TZDateTime scheduledDate,
  }) async {
    scheduleCalls++;
    pending = scheduleSuccess;
    return scheduleSuccess;
  }

  @override
  Future<bool> cancel(int id) async {
    cancelCalls++;
    if (cancelSuccess) pending = false;
    return cancelSuccess;
  }

  @override
  Future<bool> cancelAll() async {
    if (cancelSuccess) pending = false;
    return cancelSuccess;
  }

  @override
  Future<bool> hasPending(int id) async => pending;
}

class _FakeTimezoneGateway implements ReminderTimezoneGateway {
  final String? timezoneIdentifier;
  final bool timezoneError;

  _FakeTimezoneGateway({this.timezoneIdentifier, this.timezoneError = false});

  @override
  Future<String> getTimezoneIdentifier() async {
    if (timezoneError) {
      throw StateError('timezone unavailable');
    }
    return timezoneIdentifier!;
  }

  @override
  tz.Location resolveLocation(String identifier) => tz.getLocation(identifier);
}

class _DelayedNotificationGateway extends _FakeNotificationGateway {
  _DelayedNotificationGateway() : super(permission: true);

  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<bool> scheduleDaily({
    required int id,
    required tz.TZDateTime scheduledDate,
  }) async {
    started.complete();
    await release.future;
    return super.scheduleDaily(id: id, scheduledDate: scheduledDate);
  }
}
