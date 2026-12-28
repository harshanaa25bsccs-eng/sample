import 'package:sembast/sembast.dart';

Future<Database> openTodoDatabase() =>
    Future.error(UnsupportedError('VoiceTodo storage is unavailable on this platform.'));
