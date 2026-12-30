import 'package:flutter_test/flutter_test.dart';
import 'package:voice_todo/models/todo_task.dart';
import 'package:voice_todo/services/daily_progress_service.dart';

void main() {
  test('computes daily completion rate, subtasks, overdue, and high-priority remaining', () {
    final service = DailyProgressService(
      clock: () => DateTime(2026, 12, 29, 14),
    );
    final tasks = [
      TodoTask(
        id: 't1',
        title: 'Finish lab report',
        createdAt: DateTime(2026, 12, 28, 9),
        dueAt: DateTime(2026, 12, 29, 10),
        priority: 'High',
        completed: true,
        subtasks: const [
          TodoSubtask(id: 's1', title: 'Draft', completed: true),
          TodoSubtask(id: 's2', title: 'Submit', completed: true),
        ],
      ),
      TodoTask(
        id: 't2',
        title: 'Study for quiz',
        createdAt: DateTime(2026, 12, 28, 10),
        dueAt: DateTime(2026, 12, 29, 16),
        priority: 'High',
        subtasks: const [
          TodoSubtask(id: 's3', title: 'Notes', completed: true),
          TodoSubtask(id: 's4', title: 'Practice'),
        ],
      ),
      TodoTask(
        id: 't3',
        title: 'Pay electricity bill',
        createdAt: DateTime(2026, 12, 27, 9),
        dueAt: DateTime(2026, 12, 28, 18),
        priority: 'Medium',
      ),
    ];

    final snap = service.todaySnapshot(tasks);

    expect(snap.scheduledToday, 2);
    expect(snap.completedToday, 1);
    expect(snap.remainingToday, 1);
    expect(snap.percentComplete, 50);
    expect(snap.overdueCount, 1);
    expect(snap.highPriorityRemaining, 1);
    expect(snap.completedSubtasksToday, 3);
    expect(snap.totalSubtasksToday, 4);

    final summary = service.summaryText(tasks);
    expect(summary, contains('50% complete'));
    expect(summary, contains('1 of 2 tasks done'));
    expect(summary, contains('Steps: 3/4'));
    expect(summary, contains('1 overdue'));
  });

  test('computes multi-day completion streak and 7-day history', () {
    final service = DailyProgressService(
      clock: () => DateTime(2026, 12, 29, 10),
    );
    final tasks = [
      TodoTask(
        id: 'd1',
        title: 'Yesterday task',
        createdAt: DateTime(2026, 12, 27, 9),
        dueAt: DateTime(2026, 12, 28, 10),
        completed: true,
      ),
      TodoTask(
        id: 'd2',
        title: 'Two days ago task',
        createdAt: DateTime(2026, 12, 26, 9),
        dueAt: DateTime(2026, 12, 27, 10),
        completed: true,
      ),
      TodoTask(
        id: 'd3',
        title: 'Today pending task',
        createdAt: DateTime(2026, 12, 28, 9),
        dueAt: DateTime(2026, 12, 29, 15),
      ),
    ];

    expect(service.completionStreak(tasks), 2);
    final history = service.last7Days(tasks);
    expect(history, hasLength(7));
    expect(history.last.date, DateTime(2026, 12, 29));
    expect(history[5].percentComplete, 100);
  });

  test('handles empty schedule cleanly in English and Tamil', () {
    final service = DailyProgressService(
      clock: () => DateTime(2026, 12, 29, 10),
    );
    expect(service.todaySnapshot(const []).percentComplete, 0);
    expect(
      service.summaryText(const []),
      contains('No tasks scheduled for today'),
    );
    expect(
      service.summaryText(const [], isTamil: true),
      contains('இன்று திட்டமிடப்பட்ட பணிகள் இல்லை'),
    );
  });
}
