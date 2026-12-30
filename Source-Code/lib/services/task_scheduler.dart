import '../models/todo_task.dart';

class ScheduleResult {
  const ScheduleResult({
    required this.updatedTasks,
    required this.scheduledTasks,
  });

  final List<TodoTask> updatedTasks;
  final List<TodoTask> scheduledTasks;
}

class TaskScheduler {
  TaskScheduler({
    DateTime Function()? clock,
    this.dayStartHour = 9,
    this.dayEndHour = 21,
    this.slotDuration = const Duration(hours: 1),
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final int dayStartHour;
  final int dayEndHour;
  final Duration slotDuration;

  ScheduleResult scheduleForToday(List<TodoTask> tasks) =>
      _assignUpcomingToday(tasks, includeOverdue: false);

  ScheduleResult schedulePendingReminders(List<TodoTask> tasks) =>
      _assignUpcomingToday(tasks, includeOverdue: true);

  ScheduleResult planWeek(List<TodoTask> tasks, {int days = 7}) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final horizonDays = days < 1 ? 7 : days;

    final needsSlot = tasks.where((task) {
      if (task.completed) return false;
      if (task.dueAt == null) return true;
      return !task.dueAt!.isAfter(now);
    }).toList()
      ..sort((a, b) {
        final priorityCompare = a.priorityRank.compareTo(b.priorityRank);
        if (priorityCompare != 0) return priorityCompare;
        return a.createdAt.compareTo(b.createdAt);
      });

    if (needsSlot.isEmpty) {
      return ScheduleResult(
        updatedTasks: List<TodoTask>.from(tasks),
        scheduledTasks: const [],
      );
    }

    final occupiedByDay = List<List<DateTime>>.generate(
      horizonDays,
      (_) => <DateTime>[],
    );
    final loadByDay = List<int>.filled(horizonDays, 0);

    for (final task in tasks) {
      if (task.completed || task.dueAt == null) continue;
      final due = task.dueAt!;
      if (!due.isAfter(now)) continue;
      final dueDay = DateTime(due.year, due.month, due.day);
      final dayOffset = dueDay.difference(today).inDays;
      if (dayOffset >= 0 && dayOffset < horizonDays) {
        occupiedByDay[dayOffset].add(due);
        loadByDay[dayOffset]++;
      }
    }

    final assignments = <String, TodoTask>{};
    final scheduled = <TodoTask>[];

    for (final task in needsSlot) {
      // Pick the least-loaded day in the upcoming week (tie-breaking by earliest day).
      var chosenOffset = 0;
      for (var offset = 1; offset < horizonDays; offset++) {
        if (loadByDay[offset] < loadByDay[chosenOffset]) {
          chosenOffset = offset;
        }
      }

      final day = today.add(Duration(days: chosenOffset));
      final start = chosenOffset == 0
          ? _firstAvailableStart(now, day)
          : DateTime(day.year, day.month, day.day, dayStartHour);
      final endOfWindow = DateTime(day.year, day.month, day.day, dayEndHour);
      final endOfDay = DateTime(day.year, day.month, day.day, 23, 30);

      var slot = _nextOpenSlot(start, occupiedByDay[chosenOffset], endOfWindow);
      if (slot == null) {
        slot = _nextOpenSlot(
          start.isAfter(endOfWindow) ? start : endOfWindow,
          occupiedByDay[chosenOffset],
          endOfDay,
          step: const Duration(minutes: 30),
        );
      }
      if (slot == null) {
        final fallback = DateTime(day.year, day.month, day.day, 23, 45);
        slot = fallback.isAfter(now) ? fallback : now.add(const Duration(minutes: 5));
      }

      final updated = task.copyWith(dueAt: slot);
      assignments[task.id] = updated;
      scheduled.add(updated);
      occupiedByDay[chosenOffset].add(slot);
      loadByDay[chosenOffset]++;
    }

    scheduled.sort((a, b) => a.dueAt!.compareTo(b.dueAt!));

    final updatedTasks = tasks
        .map((task) => assignments[task.id] ?? task)
        .toList();

    return ScheduleResult(
      updatedTasks: updatedTasks,
      scheduledTasks: scheduled,
    );
  }

  ScheduleResult _assignUpcomingToday(
    List<TodoTask> tasks, {
    required bool includeOverdue,
  }) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);

    final needsSlot = tasks.where((task) {
      if (task.completed) return false;
      if (task.dueAt == null) return true;
      return includeOverdue && !task.dueAt!.isAfter(now);
    }).toList()
      ..sort((a, b) {
        final priorityCompare = a.priorityRank.compareTo(b.priorityRank);
        if (priorityCompare != 0) return priorityCompare;
        return a.createdAt.compareTo(b.createdAt);
      });

    if (needsSlot.isEmpty) {
      return ScheduleResult(
        updatedTasks: List<TodoTask>.from(tasks),
        scheduledTasks: const [],
      );
    }

    final occupiedStarts = <DateTime>[];
    for (final task in tasks) {
      if (task.completed || task.dueAt == null) continue;
      final due = task.dueAt!;
      if (includeOverdue && !due.isAfter(now)) continue;
      if (due.year == today.year &&
          due.month == today.month &&
          due.day == today.day) {
        occupiedStarts.add(due);
      }
    }

    var cursor = _firstAvailableStart(now, today);
    final endOfWindow = DateTime(today.year, today.month, today.day, dayEndHour);
    final endOfDay = DateTime(today.year, today.month, today.day, 23, 30);

    final assignments = <String, TodoTask>{};
    final scheduled = <TodoTask>[];

    for (final task in needsSlot) {
      var slot = _nextOpenSlot(cursor, occupiedStarts, endOfWindow);
      if (slot == null) {
        slot = _nextOpenSlot(
          cursor.isAfter(endOfWindow) ? cursor : endOfWindow,
          occupiedStarts,
          endOfDay,
          step: const Duration(minutes: 30),
        );
      }
      if (slot == null) {
        final fallback = DateTime(today.year, today.month, today.day, 23, 45);
        slot = fallback.isAfter(now) ? fallback : now.add(const Duration(minutes: 5));
      }

      final updated = task.copyWith(dueAt: slot);
      assignments[task.id] = updated;
      scheduled.add(updated);
      occupiedStarts.add(slot);
      cursor = slot.add(
        slot.isBefore(endOfWindow)
            ? slotDuration
            : const Duration(minutes: 30),
      );
    }

    final updatedTasks = tasks
        .map((task) => assignments[task.id] ?? task)
        .toList();

    return ScheduleResult(
      updatedTasks: updatedTasks,
      scheduledTasks: scheduled,
    );
  }

  DateTime _firstAvailableStart(DateTime now, DateTime today) {
    final defaultStart =
        DateTime(today.year, today.month, today.day, dayStartHour);
    if (!now.isAfter(defaultStart)) return defaultStart;

    final nextHour = now.minute == 0 && now.second == 0 && now.millisecond == 0
        ? DateTime(now.year, now.month, now.day, now.hour)
        : DateTime(now.year, now.month, now.day, now.hour + 1);

    final cap = DateTime(today.year, today.month, today.day, 23, 30);
    return nextHour.isAfter(cap) ? cap : nextHour;
  }

  DateTime? _nextOpenSlot(
    DateTime start,
    List<DateTime> occupied,
    DateTime limit, {
    Duration? step,
  }) {
    final increment = step ?? slotDuration;
    var candidate = start;
    while (!candidate.isAfter(limit)) {
      final candidateEnd = candidate.add(increment);
      final overlaps = occupied.any((existing) {
        final existingEnd = existing.add(slotDuration);
        return candidate.isBefore(existingEnd) && existing.isBefore(candidateEnd);
      });
      if (!overlaps) return candidate;
      candidate = candidate.add(increment);
    }
    return null;
  }
}
