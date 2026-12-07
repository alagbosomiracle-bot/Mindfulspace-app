import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

typedef NowProvider = DateTime Function();

class ReminderPreferences {
  final bool enabled;
  final int hour;
  final int minute;
  final String? timezoneIdentifier;

  const ReminderPreferences({
    required this.enabled,
    required this.hour,
    required this.minute,
    this.timezoneIdentifier,
  });

  static const defaultTime = TimeOfDay(hour: 20, minute: 0);
}

class ReminderStatus {
  final bool enabled;
  final bool permissionGranted;
  final bool scheduled;
  final ReminderPreferences preferences;
  final String? timezoneIdentifier;
  final String? message;

  const ReminderStatus({
    required this.enabled,
    required this.permissionGranted,
    required this.scheduled,
    required this.preferences,
    this.timezoneIdentifier,
    this.message,
  });
}

abstract interface class ReminderNotificationGateway {
  Future<void> initialize();
  Future<bool> areNotificationsEnabled();
  Future<bool> requestPermission();
  Future<bool> scheduleDaily({
    required int id,
    required tz.TZDateTime scheduledDate,
  });
  Future<bool> cancel(int id);
  Future<bool> hasPending(int id);
  Future<bool> cancelAll();
}

abstract interface class ReminderTimezoneGateway {
  Future<String> getTimezoneIdentifier();
  tz.Location resolveLocation(String identifier);
}

class FlutterReminderTimezoneGateway implements ReminderTimezoneGateway {
  @override
  Future<String> getTimezoneIdentifier() async {
    final info = await FlutterTimezone.getLocalTimezone();
    final identifier = info.identifier.trim();
    if (identifier.isEmpty) {
      throw StateError('The device timezone is unavailable.');
    }
    return identifier;
  }

  @override
  tz.Location resolveLocation(String identifier) => tz.getLocation(identifier);
}

class PluginReminderNotificationGateway implements ReminderNotificationGateway {
  static const reminderId = 76412;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('mipmap/ic_launcher');
    const initializationSettings = InitializationSettings(
      android: androidSettings,
    );

    final initialized = await _plugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (_) {},
    );
    if (initialized != true) {
      throw StateError('Notification initialization was not confirmed.');
    }

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'mindfulspace_wellness_reminders',
        'MindfulSpace wellness reminders',
        description: 'Optional gentle daily wellness reminders',
        importance: Importance.defaultImportance,
      ),
    );
    _initialized = true;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<bool> scheduleDaily({
    required int id,
    required tz.TZDateTime scheduledDate,
  }) async {
    await _plugin.zonedSchedule(
      id,
      'A little moment for you',
      "Whenever you're ready, take a moment to check in with yourself.",
      scheduledDate,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'mindfulspace_wellness_reminders',
          'MindfulSpace wellness reminders',
          channelDescription: 'Optional gentle daily wellness reminders',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'mindfulspace-auth',
    );
    return true;
  }

  @override
  Future<bool> cancel(int id) async {
    await _plugin.cancel(id);
    return true;
  }

  @override
  Future<bool> cancelAll() async {
    await _plugin.cancelAll();
    return true;
  }

  @override
  Future<bool> hasPending(int id) async {
    final pending = await _plugin.pendingNotificationRequests();
    return pending.any((request) => request.id == id);
  }
}

class DailyReminderService {
  static const reminderId = 76412;

  final ReminderNotificationGateway notificationGateway;
  final ReminderTimezoneGateway timezoneGateway;
  final NowProvider now;

  bool _tracksAccount = false;
  String? _account;
  int _accountGeneration = 0;

  void setActiveAccount(String? userId) {
    if (!_tracksAccount || _account != userId) _accountGeneration++;
    _tracksAccount = true;
    _account = userId;
  }

  Future<bool> _schedule(String userId, tz.TZDateTime date) async {
    if (_tracksAccount && _account != userId) return false;
    final generation = _accountGeneration;
    final result = await notificationGateway.scheduleDaily(
      id: reminderId,
      scheduledDate: date,
    );
    if (generation != _accountGeneration) {
      await _cancelReminder();
      return false;
    }
    return result;
  }

  Future<void> _cancelReminder() async {
    if (!await notificationGateway.cancel(reminderId)) {
      throw StateError('Reminder cancellation was not confirmed.');
    }
  }

  Future<void>? _initializing;

  Future<void> _operationTail = Future<void>.value();

  DailyReminderService({
    ReminderNotificationGateway? notificationGateway,
    ReminderTimezoneGateway? timezoneGateway,
    NowProvider? now,
  }) : notificationGateway =
           notificationGateway ?? PluginReminderNotificationGateway(),
       timezoneGateway = timezoneGateway ?? FlutterReminderTimezoneGateway(),
       now = now ?? DateTime.now;

  Future<T> _serialize<T>(Future<T> Function() operation) async {
    final previous = _operationTail;
    final completer = Completer<void>();
    _operationTail = completer.future;
    await previous;
    try {
      return await operation();
    } finally {
      completer.complete();
    }
  }

  String _enabledKey(String userId) => 'mindfulspace.reminder.enabled.$userId';
  String _hourKey(String userId) => 'mindfulspace.reminder.hour.$userId';
  String _minuteKey(String userId) => 'mindfulspace.reminder.minute.$userId';
  String _timezoneKey(String userId) =>
      'mindfulspace.reminder.timezone.$userId';

  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    try {
      tz.initializeTimeZones();
      await notificationGateway.initialize();
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  Future<ReminderPreferences> loadPreferences(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return ReminderPreferences(
      enabled: prefs.getBool(_enabledKey(userId)) ?? false,
      hour:
          prefs.getInt(_hourKey(userId)) ??
          ReminderPreferences.defaultTime.hour,
      minute:
          prefs.getInt(_minuteKey(userId)) ??
          ReminderPreferences.defaultTime.minute,
      timezoneIdentifier: prefs.getString(_timezoneKey(userId)),
    );
  }

  Future<bool> _savePreferences(
    String userId,
    ReminderPreferences preferences,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final enabledSaved = await prefs.setBool(
      _enabledKey(userId),
      preferences.enabled,
    );
    final hourSaved = await prefs.setInt(_hourKey(userId), preferences.hour);
    final minuteSaved = await prefs.setInt(
      _minuteKey(userId),
      preferences.minute,
    );
    if (preferences.timezoneIdentifier != null) {
      final timezoneSaved = await prefs.setString(
        _timezoneKey(userId),
        preferences.timezoneIdentifier!,
      );
      final saved = enabledSaved && hourSaved && minuteSaved && timezoneSaved;
      if (!saved) throw StateError('Reminder preferences could not be saved.');
      return saved;
    }
    final saved = enabledSaved && hourSaved && minuteSaved;
    if (!saved) throw StateError('Reminder preferences could not be saved.');
    return saved;
  }

  Future<ReminderStatus> getStatus(String userId) async {
    final preferences = await loadPreferences(userId);
    final permission = await notificationGateway.areNotificationsEnabled();
    String? timezoneIdentifier;
    try {
      timezoneIdentifier = await timezoneGateway.getTimezoneIdentifier();
    } catch (_) {
      timezoneIdentifier = null;
    }
    final pending = await notificationGateway.hasPending(reminderId);
    return ReminderStatus(
      enabled: preferences.enabled,
      permissionGranted: permission,
      scheduled: preferences.enabled && permission && pending,
      preferences: preferences,
      timezoneIdentifier: timezoneIdentifier,
    );
  }

  Future<ReminderStatus> enable({required String userId}) async {
    return _serialize(() async {
      if (_tracksAccount && _account != userId) {
        throw StateError('The active reminder account has changed.');
      }

      final permission = await notificationGateway.requestPermission();
      if (!permission) {
        await _cancelReminder();
        final preferences = await loadPreferences(userId);
        try {
          await _savePreferences(
            userId,
            ReminderPreferences(
              enabled: false,
              hour: preferences.hour,
              minute: preferences.minute,
              timezoneIdentifier: preferences.timezoneIdentifier,
            ),
          );
        } catch (_) {
          await _cancelReminder();
          return ReminderStatus(
            enabled: preferences.enabled,
            permissionGranted: false,
            scheduled: false,
            preferences: preferences,
            message:
                'Notification permission was denied and preferences could not be saved.',
          );
        }
        return ReminderStatus(
          enabled: false,
          permissionGranted: false,
          scheduled: false,
          preferences: await loadPreferences(userId),
          message:
              'Notification permission was denied. Enable it in Android app settings to use the reminder.',
        );
      }

      final preferences = await loadPreferences(userId);
      try {
        final timezoneIdentifier = await timezoneGateway
            .getTimezoneIdentifier();
        final location = timezoneGateway.resolveLocation(timezoneIdentifier);
        final scheduledDate = nextReminderDate(
          now(),
          location,
          preferences.hour,
          preferences.minute,
        );
        await _cancelReminder();
        final scheduled = await _schedule(userId, scheduledDate);
        if (!scheduled) {
          throw StateError('Scheduling was not confirmed.');
        }

        final updated = ReminderPreferences(
          enabled: true,
          hour: preferences.hour,
          minute: preferences.minute,
          timezoneIdentifier: timezoneIdentifier,
        );
        await _savePreferences(userId, updated);
        return ReminderStatus(
          enabled: true,
          permissionGranted: true,
          scheduled: true,
          preferences: updated,
          timezoneIdentifier: timezoneIdentifier,
          message: 'Daily reminder scheduled.',
        );
      } catch (_) {
        await _cancelReminder();
        return ReminderStatus(
          enabled: false,
          permissionGranted: permission,
          scheduled: false,
          preferences: preferences,
          message:
              'The reminder could not be scheduled. Check your timezone and try again.',
        );
      }
    });
  }

  Future<ReminderStatus> disable({required String userId}) async {
    return _serialize(() async {
      if (_tracksAccount && _account != userId) {
        throw StateError('The active reminder account has changed.');
      }

      try {
        final canceled = await notificationGateway.cancel(reminderId);
        if (!canceled) {
          final preferences = await loadPreferences(userId);
          return ReminderStatus(
            enabled: preferences.enabled,
            permissionGranted: await notificationGateway
                .areNotificationsEnabled(),
            scheduled: false,
            preferences: preferences,
            message: 'The reminder could not be canceled. Please try again.',
          );
        }

        final preferences = await loadPreferences(userId);
        final updated = ReminderPreferences(
          enabled: false,
          hour: preferences.hour,
          minute: preferences.minute,
          timezoneIdentifier: preferences.timezoneIdentifier,
        );
        await _savePreferences(userId, updated);
        return ReminderStatus(
          enabled: false,
          permissionGranted: await notificationGateway
              .areNotificationsEnabled(),
          scheduled: false,
          preferences: updated,
        );
      } catch (_) {
        final preferences = await loadPreferences(userId);
        return ReminderStatus(
          enabled: preferences.enabled,
          permissionGranted: await notificationGateway
              .areNotificationsEnabled(),
          scheduled: false,
          preferences: preferences,
          message: 'The reminder could not be canceled. Please try again.',
        );
      }
    });
  }

  Future<ReminderStatus> setTime({
    required String userId,
    required int hour,
    required int minute,
  }) async {
    return _serialize(() async {
      if (_tracksAccount && _account != userId) {
        throw StateError('The active reminder account has changed.');
      }

      if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
        throw ArgumentError('Invalid reminder time.');
      }

      final oldPreferences = await loadPreferences(userId);
      String? timezoneIdentifier = oldPreferences.timezoneIdentifier;
      try {
        timezoneIdentifier = await timezoneGateway.getTimezoneIdentifier();
      } catch (_) {}

      final updated = ReminderPreferences(
        enabled: oldPreferences.enabled,
        hour: hour,
        minute: minute,
        timezoneIdentifier: timezoneIdentifier,
      );
      try {
        await _savePreferences(userId, updated);
      } catch (_) {
        final permission = await notificationGateway.areNotificationsEnabled();
        final pending = await notificationGateway.hasPending(reminderId);
        return ReminderStatus(
          enabled: oldPreferences.enabled,
          permissionGranted: permission,
          scheduled: oldPreferences.enabled && pending,
          preferences: oldPreferences,
          timezoneIdentifier: timezoneIdentifier,
          message: 'The reminder time could not be saved. Please try again.',
        );
      }

      if (!updated.enabled) return await getStatus(userId);

      final permission = await notificationGateway.areNotificationsEnabled();
      if (!permission) {
        return ReminderStatus(
          enabled: true,
          permissionGranted: false,
          scheduled: false,
          preferences: updated,
          timezoneIdentifier: timezoneIdentifier,
          message:
              'Notification permission is disabled. Enable it in Android app settings.',
        );
      }

      try {
        if (timezoneIdentifier == null) {
          throw StateError('Timezone unavailable.');
        }
        final location = timezoneGateway.resolveLocation(timezoneIdentifier);
        await _cancelReminder();
        final scheduled = await _schedule(
          userId,
          nextReminderDate(now(), location, hour, minute),
        );
        if (!scheduled) throw StateError('Scheduling failed.');
        return ReminderStatus(
          enabled: true,
          permissionGranted: true,
          scheduled: true,
          preferences: updated,
          timezoneIdentifier: timezoneIdentifier,
          message: 'Reminder time updated.',
        );
      } catch (_) {
        return ReminderStatus(
          enabled: true,
          permissionGranted: true,
          scheduled: false,
          preferences: updated,
          timezoneIdentifier: timezoneIdentifier,
          message:
              'The reminder time changed, but scheduling failed. Retry to replace the existing reminder.',
        );
      }
    });
  }

  Future<ReminderStatus> reconcile(String userId) async {
    return _serialize(() async {
      if (_tracksAccount && _account != userId) return getStatus(userId);
      await _cancelReminder();
      final preferences = await loadPreferences(userId);
      final permission = await notificationGateway.areNotificationsEnabled();
      if (!preferences.enabled) {
        return await getStatus(userId);
      }
      if (!permission) {
        return ReminderStatus(
          enabled: true,
          permissionGranted: false,
          scheduled: false,
          preferences: preferences,
          message:
              'Notification permission is disabled. Enable it in Android app settings.',
        );
      }

      try {
        final timezoneIdentifier = await timezoneGateway
            .getTimezoneIdentifier();
        final location = timezoneGateway.resolveLocation(timezoneIdentifier);
        final scheduled = await _schedule(
          userId,
          nextReminderDate(
            now(),
            location,
            preferences.hour,
            preferences.minute,
          ),
        );
        if (!scheduled) throw StateError('Scheduling failed.');

        final updated = ReminderPreferences(
          enabled: true,
          hour: preferences.hour,
          minute: preferences.minute,
          timezoneIdentifier: timezoneIdentifier,
        );
        await _savePreferences(userId, updated);
        return ReminderStatus(
          enabled: true,
          permissionGranted: true,
          scheduled: true,
          preferences: updated,
          timezoneIdentifier: timezoneIdentifier,
        );
      } catch (_) {
        await _cancelReminder();
        return ReminderStatus(
          enabled: preferences.enabled,
          permissionGranted: permission,
          scheduled: false,
          preferences: preferences,
          message:
              'The reminder could not be reconciled. Check the timezone and retry.',
        );
      }
    });
  }

  Future<void> reconcileAccount(String? userId) async {
    await _serialize(initialize);
    if (_account != userId) return;
    if (userId == null) {
      await _serialize(() async {
        if (_account == null) await _cancelReminder();
      });
    } else {
      await reconcile(userId);
    }
  }

  Future<bool> cancelForSignOut(String userId) async {
    return _serialize(() async {
      final canceled = await notificationGateway.cancel(reminderId);
      if (!canceled) return false;
      return true;
    });
  }

  Future<bool> cancelForSignedOutStartup() async {
    return _serialize(() async {
      return notificationGateway.cancel(reminderId);
    });
  }

  Future<void> clearAccountPreferences(String userId) => _serialize(() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in [
      _enabledKey(userId),
      _hourKey(userId),
      _minuteKey(userId),
      _timezoneKey(userId),
    ]) {
      if (!await prefs.remove(key)) {
        throw StateError('Reminder preference removal was not confirmed.');
      }
    }
  });

  static tz.TZDateTime nextReminderDate(
    DateTime localNow,
    tz.Location location,
    int hour,
    int minute,
  ) {
    var candidate = tz.TZDateTime(
      location,
      localNow.year,
      localNow.month,
      localNow.day,
      hour,
      minute,
    );
    if (!candidate.isAfter(tz.TZDateTime.from(localNow, location))) {
      candidate = tz.TZDateTime(
        location,
        localNow.year,
        localNow.month,
        localNow.day + 1,
        hour,
        minute,
      );
    }
    return candidate;
  }
}
