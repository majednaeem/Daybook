import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart' show Task;

/// Task reminders on the phone: a notification at the task's date and time.
///
/// The phone keeps the schedule itself, so reminders ring even when the app is closed
/// and without internet. Each time the app loads the open tasks, [sync] makes the
/// phone's schedule match them (new times added, finished or deleted tasks removed).
/// Only on Android; in Chrome and in tests it does nothing.
class Reminders {
  Reminders._();
  static final Reminders instance = Reminders._();

  /// Turned off in widget tests (no phone there).
  static bool enabled = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _exact = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'task_reminders',
      'Task reminders',
      channelDescription: 'A reminder when a task is due',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_daybook',
      color: Color(0xFF1B3F94),
    ),
  );

  Future<bool> _init() async {
    if (!enabled) return false;
    if (_ready) return true;
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
      await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_daybook')));
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      _exact = await android?.canScheduleExactNotifications() ?? false;
      _ready = true;
    } catch (e) {
      debugPrint('Reminders could not start: $e');
    }
    return _ready;
  }

  /// Asks Android to allow on-time reminders (opens a settings page on Android 14+).
  Future<void> askForExactTime() async {
    if (!await _init()) return;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestExactAlarmsPermission();
    _exact = await android?.canScheduleExactNotifications() ?? false;
  }

  /// Makes the phone's reminders match these open tasks.
  Future<void> sync(List<Task> openTasks, {required String title}) async {
    if (!await _init()) return;
    try {
      await _plugin.cancelAllPendingNotifications();
      final now = DateTime.now();
      for (final task in openTasks) {
        final at = task.remindAt;
        if (task.isDone || at == null || !at.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: task.id.hashCode & 0x7fffffff,
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: _details,
          androidScheduleMode:
              _exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: task.title,
        );
      }
    } catch (e) {
      debugPrint('Reminders could not be scheduled: $e');
    }
  }
}
