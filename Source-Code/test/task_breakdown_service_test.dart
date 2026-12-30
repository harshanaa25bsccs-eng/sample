import 'package:flutter_test/flutter_test.dart';
import 'package:voice_todo/models/todo_task.dart';
import 'package:voice_todo/services/task_breakdown_service.dart';

void main() {
  const service = TaskBreakdownService();

  test('breaks a college assignment into study-focused steps', () {
    final task = TodoTask(
      id: 'assign-1',
      title: 'Finish my assignment',
      createdAt: DateTime(2026, 12, 29, 9),
      category: 'College',
    );

    final steps = service.breakDown(task);

    expect(steps.length, 5);
    expect(steps.first.id, 'assign-1-step-1');
    expect(steps.first.completed, isFalse);
    expect(steps.last.title.toLowerCase(), contains('submit'));
  });

  test('breaks a shopping task into errand-focused steps', () {
    final task = TodoTask(
      id: 'shop-1',
      title: 'Buy groceries',
      createdAt: DateTime(2026, 12, 29, 9),
      category: 'Shopping',
    );

    final steps = service.breakDown(task);

    expect(steps.length, 4);
    expect(steps.any((step) => step.title.toLowerCase().contains('list')), isTrue);
  });

  test('provides generic actionable steps for unknown task types', () {
    final task = TodoTask(
      id: 'other-1',
      title: 'Learn guitar chords',
      createdAt: DateTime(2026, 12, 29, 9),
    );

    final steps = service.breakDown(task);

    expect(steps.length, 5);
    expect(steps.every((step) => step.title.isNotEmpty), isTrue);
  });

  test('supports Tamil breakdown steps', () {
    final task = TodoTask(
      id: 'ta-1',
      title: 'தேர்வுக்கு படி',
      createdAt: DateTime(2026, 12, 29, 9),
    );

    final steps = service.breakDown(task, isTamil: true);

    expect(steps, isNotEmpty);
    expect(steps.first.title, contains('சரிபார்க்கவும்'));
  });
}
