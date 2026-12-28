import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:voice_todo/models/todo_task.dart';
import 'package:voice_todo/services/task_repository.dart';

void main() {
  test('saves and reloads task details from the database', () async {
    final database =
        await newDatabaseFactoryMemory().openDatabase('voice_todo_test');
    final repository = TaskRepository(database: database);
    final task = TodoTask(
      id: 'task-1',
      title: 'Finish assignment',
      createdAt: DateTime(2026, 12, 28, 8),
      dueAt: DateTime(2026, 12, 29, 17),
      category: 'College',
      priority: 'High',
      repeatWeekday: DateTime.monday,
    );

    await repository.save([task]);

    final loaded = await repository.load();
    expect(loaded, hasLength(1));
    expect(loaded.single.id, task.id);
    expect(loaded.single.title, task.title);
    expect(loaded.single.createdAt, task.createdAt);
    expect(loaded.single.dueAt, task.dueAt);
    expect(loaded.single.category, task.category);
    expect(loaded.single.priority, task.priority);
    expect(loaded.single.repeatWeekday, task.repeatWeekday);
    await database.close();
  });
}
