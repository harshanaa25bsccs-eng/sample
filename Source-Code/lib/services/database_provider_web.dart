import 'package:sembast_web/sembast_web.dart';

Future<Database> openTodoDatabase() =>
    databaseFactoryWeb.openDatabase('voice_todo.db');
