import '../models/todo_task.dart';

class DailyProgressSnapshot {
  const DailyProgressSnapshot({
    required this.date,
    required this.scheduledToday,
    required this.completedToday,
    required this.remainingToday,
    required this.overdueCount,
    required this.highPriorityRemaining,
    required this.completedSubtasksToday,
    required this.totalSubtasksToday,
  });

  final DateTime date;
  final int scheduledToday;
  final int completedToday;
  final int remainingToday;
  final int overdueCount;
  final int highPriorityRemaining;
  final int completedSubtasksToday;
  final int totalSubtasksToday;

  double get completionRate =>
      scheduledToday == 0 ? 0.0 : completedToday / scheduledToday;

  int get percentComplete => (completionRate * 100).round();
}

class DailyProgressService {
  DailyProgressService({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  DailyProgressSnapshot todaySnapshot(List<TodoTask> tasks) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return snapshotForDay(tasks, today);
  }

  DailyProgressSnapshot snapshotForDay(List<TodoTask> tasks, DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    var scheduled = 0;
    var completed = 0;
    var remaining = 0;
    var overdue = 0;
    var highRemaining = 0;
    var completedSteps = 0;
    var totalSteps = 0;

    for (final task in tasks) {
      final due = task.dueAt;
      if (due != null) {
        final dueDay = DateTime(due.year, due.month, due.day);
        if (dueDay == dayStart) {
          scheduled++;
          completedSteps += task.completedSubtasksCount;
          totalSteps += task.subtasks.length;
          if (task.completed) {
            completed++;
          } else {
            remaining++;
            if (task.priority.toLowerCase() == 'high') {
              highRemaining++;
            }
          }
        } else if (!task.completed && dueDay.isBefore(dayStart)) {
          overdue++;
        }
      }
    }

    return DailyProgressSnapshot(
      date: dayStart,
      scheduledToday: scheduled,
      completedToday: completed,
      remainingToday: remaining,
      overdueCount: overdue,
      highPriorityRemaining: highRemaining,
      completedSubtasksToday: completedSteps,
      totalSubtasksToday: totalSteps,
    );
  }

  List<DailyProgressSnapshot> last7Days(List<TodoTask> tasks) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return List<DailyProgressSnapshot>.generate(
      7,
      (index) => snapshotForDay(
        tasks,
        today.subtract(Duration(days: 6 - index)),
      ),
    );
  }

  int completionStreak(List<TodoTask> tasks, {int maxLookback = 30}) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    var streak = 0;

    for (var offset = 0; offset < maxLookback; offset++) {
      final snap = snapshotForDay(tasks, today.subtract(Duration(days: offset)));
      if (snap.scheduledToday > 0 && snap.remainingToday == 0) {
        streak++;
      } else if (offset == 0) {
        // Today might still be in progress; keep counting prior completed days.
        continue;
      } else {
        break;
      }
    }

    return streak;
  }

  String summaryText(List<TodoTask> tasks, {bool isTamil = false}) {
    final snap = todaySnapshot(tasks);
    final streak = completionStreak(tasks);
    if (isTamil) {
      if (snap.scheduledToday == 0) {
        return 'இன்று திட்டமிடப்பட்ட பணிகள் இல்லை. ${snap.overdueCount} தாமதமான பணிகள் உள்ளன.';
      }
      final stepNote = snap.totalSubtasksToday > 0
          ? ' படிகள்: ${snap.completedSubtasksToday}/${snap.totalSubtasksToday}.'
          : '';
      return 'இன்றைய முன்னேற்றம்: ${snap.percentComplete}% (${snap.completedToday}/${snap.scheduledToday} முடிந்தன, ${snap.remainingToday} மீதம்).$stepNote';
    }

    if (snap.scheduledToday == 0) {
      final overdueText = snap.overdueCount > 0
          ? ' ${snap.overdueCount} overdue.'
          : '';
      return 'No tasks scheduled for today yet.$overdueText';
    }

    final parts = <String>[
      'Daily progress: ${snap.percentComplete}% complete (${snap.completedToday} of ${snap.scheduledToday} tasks done, ${snap.remainingToday} left).',
      if (snap.highPriorityRemaining > 0)
        '${snap.highPriorityRemaining} high-priority remaining.',
      if (snap.totalSubtasksToday > 0)
        'Steps: ${snap.completedSubtasksToday}/${snap.totalSubtasksToday}.',
      if (snap.overdueCount > 0) '${snap.overdueCount} overdue.',
      if (streak > 1) '$streak-day streak.',
    ];
    return parts.join(' ');
  }
}
