import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/todo_task.dart';

class ReminderBatchResult {
  const ReminderBatchResult({
    required this.eligibleCount,
    required this.scheduledCount,
    required this.failedCount,
    required this.platformSupported,
  });

  final int eligibleCount;
  final int scheduledCount;
  final int failedCount;
  final bool platformSupported;
}

class ReminderService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get isSupported => _supported;

  Future<bool?> initialize() async {
    if (!_supported) return null;
    tz_data.initializeTimeZones();
    final localZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localZone));
    const android = AndroidInitializationSettings('@drawable/ic_notification');
    await _plugin.initialize(
      const InitializationSettings(android: android),
    );
    final permission = await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    return permission != false;
  }

  Future<void> schedule(TodoTask task) async {
    if (!_supported || task.dueAt == null || task.completed) return;
    final dueAt = task.dueAt!;
    if (!dueAt.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
      task.id.hashCode,
      'VoiceTodo reminder',
      task.title,
      tz.TZDateTime.from(dueAt, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'task_reminders',
          'Task reminders',
          channelDescription: 'Notifications for upcoming tasks',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<ReminderBatchResult> schedulePending(List<TodoTask> tasks) async {
    final now = DateTime.now();
    final eligible = tasks
        .where(
          (task) =>
              !task.completed && task.dueAt != null && task.dueAt!.isAfter(now),
        )
        .toList();
    if (!_supported) {
      return ReminderBatchResult(
        eligibleCount: eligible.length,
        scheduledCount: 0,
        failedCount: 0,
        platformSupported: false,
      );
    }
    var scheduledCount = 0;
    var failedCount = 0;
    for (final task in eligible) {
      try {
        await schedule(task);
        scheduledCount++;
      } catch (_) {
        failedCount++;
      }
    }
    return ReminderBatchResult(
      eligibleCount: eligible.length,
      scheduledCount: scheduledCount,
      failedCount: failedCount,
      platformSupported: true,
    );
  }

  Future<void> cancel(TodoTask task) async {
    if (_supported) await _plugin.cancel(task.id.hashCode);
  }
}
