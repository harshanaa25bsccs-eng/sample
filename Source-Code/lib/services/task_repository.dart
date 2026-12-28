import 'package:sembast/sembast.dart';

import '../models/todo_task.dart';
import 'database_provider_stub.dart'
    if (dart.library.io) 'database_provider_io.dart'
    if (dart.library.html) 'database_provider_web.dart' as database_provider;

class TaskRepository {
  TaskRepository({Database? database}) {
    if (database != null) _database = Future.value(database);
  }

  static final _tasks = stringMapStoreFactory.store('tasks');
  Future<Database>? _database;

  Future<Database> _openDatabase() =>
      _database ??= database_provider.openTodoDatabase();

  Future<List<TodoTask>> load() async {
    final database = await _openDatabase();
    final records = await _tasks.find(
      database,
      finder: Finder(sortOrders: [SortOrder('createdAt')]),
    );
    return records.map((record) => TodoTask.fromJson(record.value)).toList();
  }

  Future<void> save(List<TodoTask> tasks) async {
    final database = await _openDatabase();
    await database.transaction((transaction) async {
      await _tasks.delete(transaction);
      for (final task in tasks) {
        await _tasks.record(task.id).put(transaction, task.toJson());
      }
    });
  }
}
