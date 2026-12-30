import 'package:flutter_test/flutter_test.dart';
import 'package:voice_todo/models/todo_task.dart';
import 'package:voice_todo/services/study_timetable_service.dart';

void main() {
  test('builds a prioritized study timetable from college and study tasks', () {
    final service = StudyTimetableService(
      clock: () => DateTime(2026, 12, 29, 10),
    );
    final tasks = [
      TodoTask(
        id: 't1',
        title: 'Study Physics chapter 5',
        createdAt: DateTime(2026, 12, 28, 9),
        category: 'College',
        priority: 'Low',
      ),
      TodoTask(
        id: 't2',
        title: 'Prepare for Math exam',
        createdAt: DateTime(2026, 12, 28, 10),
        category: 'College',
        priority: 'High',
      ),
      TodoTask(
        id: 't3',
        title: 'Buy groceries',
        createdAt: DateTime(2026, 12, 28, 11),
        category: 'Shopping',
        priority: 'High',
      ),
    ];

    final blocks = service.buildTimetable(tasks, days: 3);

    expect(blocks, isNotEmpty);
    // High-priority Math task should come first, and Shopping should be excluded.
    expect(blocks.first.subject, contains('Math'));
    expect(blocks.first.start, DateTime(2026, 12, 29, 16));
    expect(
      blocks.any((b) => b.subject.toLowerCase().contains('groceries')),
      isFalse,
    );
    // Odd day (index 1) and final day (index 2) include revision blocks.
    expect(blocks.any((b) => b.type == 'revision'), isTrue);
  });

  test('includes explicitly requested subjects and converts blocks to tasks', () {
    final service = StudyTimetableService(
      clock: () => DateTime(2026, 12, 29, 10),
    );

    final blocks = service.buildTimetable(
      const [],
      extraSubjects: const ['Chemistry', 'History'],
      days: 2,
    );
    final todoTasks = service.toTodoTasks(blocks);

    expect(blocks.first.subject, 'Chemistry');
    expect(blocks[1].subject, 'History');
    expect(todoTasks.length, blocks.length);
    expect(todoTasks.every((t) => t.category == 'College'), isTrue);
    expect(todoTasks.first.title, 'Study Chemistry');
    expect(todoTasks.first.dueAt, DateTime(2026, 12, 29, 16));
  });

  test('falls back to default subjects when no study tasks exist', () {
    final service = StudyTimetableService(
      clock: () => DateTime(2026, 12, 29, 10),
    );

    final blocks = service.buildTimetable(const [], days: 2);

    expect(blocks, isNotEmpty);
    expect(blocks.first.subject, 'Core Subject 1');
  });
}
