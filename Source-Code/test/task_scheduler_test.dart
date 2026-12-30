import 'package:flutter_test/flutter_test.dart';
import 'package:voice_todo/models/todo_task.dart';
import 'package:voice_todo/services/task_scheduler.dart';

void main() {
  test('schedules unscheduled pending tasks today in priority order without colliding with existing slots', () {
    final scheduler = TaskScheduler(
      clock: () => DateTime(2026, 12, 29, 9, 15),
    );
    final tasks = [
      TodoTask(
        id: 'existing',
        title: 'Team standup',
        createdAt: DateTime(2026, 12, 28, 8),
        dueAt: DateTime(2026, 12, 29, 10),
        priority: 'Medium',
      ),
      TodoTask(
        id: 'low',
        title: 'Organize desk',
        createdAt: DateTime(2026, 12, 28, 9),
        priority: 'Low',
      ),
      TodoTask(
        id: 'high',
        title: 'Submit assignment',
        createdAt: DateTime(2026, 12, 28, 10),
        priority: 'High',
      ),
      TodoTask(
        id: 'medium',
        title: 'Buy groceries',
        createdAt: DateTime(2026, 12, 28, 11),
        priority: 'Medium',
      ),
      TodoTask(
        id: 'done',
        title: 'Old finished task',
        createdAt: DateTime(2026, 12, 27, 10),
        completed: true,
      ),
      TodoTask(
        id: 'future',
        title: 'Dentist appointment',
        createdAt: DateTime(2026, 12, 28, 12),
        dueAt: DateTime(2026, 12, 31, 14),
      ),
    ];

    final result = scheduler.scheduleForToday(tasks);

    expect(result.scheduledTasks.map((t) => t.id), ['high', 'medium', 'low']);
    // 10 AM is occupied by 'existing', so high skips straight to 11 AM.
    expect(result.scheduledTasks[0].dueAt, DateTime(2026, 12, 29, 11));
    expect(result.scheduledTasks[1].dueAt, DateTime(2026, 12, 29, 12));
    expect(result.scheduledTasks[2].dueAt, DateTime(2026, 12, 29, 13));

    final existingAfter =
        result.updatedTasks.firstWhere((t) => t.id == 'existing');
    final doneAfter = result.updatedTasks.firstWhere((t) => t.id == 'done');
    final futureAfter = result.updatedTasks.firstWhere((t) => t.id == 'future');

    expect(existingAfter.dueAt, DateTime(2026, 12, 29, 10));
    expect(doneAfter.dueAt, isNull);
    expect(futureAfter.dueAt, DateTime(2026, 12, 31, 14));
  });

  test('starts at the default workday hour when invoked early in the morning', () {
    final scheduler = TaskScheduler(
      clock: () => DateTime(2026, 12, 29, 7, 30),
    );
    final result = scheduler.scheduleForToday([
      TodoTask(
        id: 'task-1',
        title: 'Morning review',
        createdAt: DateTime(2026, 12, 28, 8),
        priority: 'High',
      ),
    ]);

    expect(result.scheduledTasks.single.dueAt, DateTime(2026, 12, 29, 9));
  });

  test('returns no newly scheduled tasks when all pending tasks already have dates', () {
    final scheduler = TaskScheduler(
      clock: () => DateTime(2026, 12, 29, 10),
    );
    final result = scheduler.scheduleForToday([
      TodoTask(
        id: 'task-1',
        title: 'Call client',
        createdAt: DateTime(2026, 12, 28, 8),
        dueAt: DateTime(2026, 12, 29, 15),
      ),
    ]);

    expect(result.scheduledTasks, isEmpty);
    expect(result.updatedTasks.single.dueAt, DateTime(2026, 12, 29, 15));
  });

  test('assigns future reminder slots to both undated and overdue pending tasks', () {
    final scheduler = TaskScheduler(
      clock: () => DateTime(2026, 12, 29, 10, 10),
    );
    final tasks = [
      TodoTask(
        id: 'overdue',
        title: 'Reply to email',
        createdAt: DateTime(2026, 12, 27, 9),
        dueAt: DateTime(2026, 12, 28, 17),
        priority: 'High',
      ),
      TodoTask(
        id: 'undated',
        title: 'Read chapter 4',
        createdAt: DateTime(2026, 12, 28, 9),
        priority: 'Medium',
      ),
      TodoTask(
        id: 'future',
        title: 'Doctor visit',
        createdAt: DateTime(2026, 12, 28, 10),
        dueAt: DateTime(2026, 12, 29, 12),
      ),
      TodoTask(
        id: 'done',
        title: 'Submitted form',
        createdAt: DateTime(2026, 12, 26, 8),
        dueAt: DateTime(2026, 12, 27, 10),
        completed: true,
      ),
    ];

    final result = scheduler.schedulePendingReminders(tasks);

    expect(result.scheduledTasks.map((t) => t.id), ['overdue', 'undated']);
    expect(result.scheduledTasks[0].dueAt, DateTime(2026, 12, 29, 11));
    // 12 PM is already occupied by the future task, so undated moves to 1 PM.
    expect(result.scheduledTasks[1].dueAt, DateTime(2026, 12, 29, 13));
    expect(
      result.updatedTasks.firstWhere((t) => t.id == 'future').dueAt,
      DateTime(2026, 12, 29, 12),
    );
    expect(
      result.updatedTasks.firstWhere((t) => t.id == 'done').dueAt,
      DateTime(2026, 12, 27, 10),
    );
  });

  test('plans unscheduled and overdue tasks across the entire week balanced by load', () {
    final scheduler = TaskScheduler(
      clock: () => DateTime(2026, 12, 29, 10, 0),
    );
    final tasks = [
      // Today already has 2 fixed future tasks, so new tasks should spread to lighter days.
      TodoTask(
        id: 'fixed-1',
        title: 'Standup',
        createdAt: DateTime(2026, 12, 28, 8),
        dueAt: DateTime(2026, 12, 29, 11),
      ),
      TodoTask(
        id: 'fixed-2',
        title: 'Demo',
        createdAt: DateTime(2026, 12, 28, 8),
        dueAt: DateTime(2026, 12, 29, 15),
      ),
      TodoTask(
        id: 'h1',
        title: 'Finish report',
        createdAt: DateTime(2026, 12, 28, 9),
        priority: 'High',
      ),
      TodoTask(
        id: 'm1',
        title: 'Buy groceries',
        createdAt: DateTime(2026, 12, 28, 10),
        priority: 'Medium',
      ),
      TodoTask(
        id: 'overdue',
        title: 'Pay bill',
        createdAt: DateTime(2026, 12, 27, 9),
        dueAt: DateTime(2026, 12, 28, 17),
        priority: 'High',
      ),
      TodoTask(
        id: 'done',
        title: 'Archived item',
        createdAt: DateTime(2026, 12, 26, 8),
        completed: true,
      ),
    ];

    final result = scheduler.planWeek(tasks);

    expect(result.scheduledTasks, hasLength(3));
    // Least-loaded days are Dec 30, Dec 31, Jan 1 (today already has 2 fixed tasks).
    final dates = result.scheduledTasks
        .map((t) => DateTime(t.dueAt!.year, t.dueAt!.month, t.dueAt!.day))
        .toList();
    expect(dates, [
      DateTime(2026, 12, 30),
      DateTime(2026, 12, 31),
      DateTime(2027, 1, 1),
    ]);
    // Fixed and completed tasks remain untouched.
    expect(
      result.updatedTasks.firstWhere((t) => t.id == 'fixed-1').dueAt,
      DateTime(2026, 12, 29, 11),
    );
    expect(
      result.updatedTasks.firstWhere((t) => t.id == 'done').dueAt,
      isNull,
    );
  });
}
