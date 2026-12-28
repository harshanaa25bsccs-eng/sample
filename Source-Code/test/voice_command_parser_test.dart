import 'package:flutter_test/flutter_test.dart';
import 'package:voice_todo/services/voice_command_parser.dart';

void main() {
  final parser = VoiceCommandParser(
    clock: () => DateTime(2026, 12, 28, 8),
  );

  test('extracts a clean title, category, priority, and date from an add command', () {
    final command = parser.parse(
      'Add a task to finish my assignment tomorrow at 5 PM high priority',
    );

    expect(command.type, CommandType.add);
    expect(command.title, 'Finish my assignment');
    expect(command.category, 'College');
    expect(command.priority, 'High');
    expect(command.dueAt, DateTime(2026, 12, 29, 17));
  });

  test('recognizes an every-Monday recurring reminder', () {
    final command = parser.parse('Remind me to buy groceries every Monday');

    expect(command.type, CommandType.add);
    expect(command.category, 'Shopping');
    expect(command.repeatWeekday, DateTime.monday);
    expect(command.dueAt, DateTime(2027, 1, 4, 9));
    expect(
      parser.parse('Remind me every Monday').title,
      'Reminder',
    );
  });

  test('turns a spoken deadline change into an edit command', () {
    final command = parser.parse('Change my assignment deadline to Friday');

    expect(command.type, CommandType.edit);
    expect(command.target, 'assignment');
    expect(command.dueAt, DateTime(2027, 1, 1, 9));
    expect(
      parser.parse('Add a task to finish my assignment by Friday').title,
      'Finish my assignment',
    );
  });

  test('sets the time on a named task', () {
    final command = parser.parse('Set the meeting at 10 AM');

    expect(command.type, CommandType.edit);
    expect(command.target, 'meeting');
    expect(command.dueAt, DateTime(2026, 12, 28, 10));
  });

  test('separates delete confirmation candidates from view and completion commands', () {
    expect(parser.parse('Delete shopping task').type, CommandType.delete);
    expect(parser.parse('Mark my assignment as completed').type, CommandType.complete);
    expect(parser.parse('What are my tasks today?').filter, 'today');
    expect(parser.parse('What is pending?').filter, 'pending');
    expect(parser.parse('Read my tasks').filter, 'today');
    expect(parser.parse('Give me a weekly summary').filter, 'week');
    expect(parser.parse('Give me a daily summary').filter, 'daily_summary');
    expect(parser.parse('Search for assignment').query, 'assignment');
    expect(parser.parse('Delete shopping task').target, 'shopping');
  });

  test('recognizes Tamil add and date phrases', () {
    final command = parser.parse('சேர் groceries நாளை');

    expect(command.type, CommandType.add);
    expect(command.dueAt, DateTime(2026, 12, 29, 9));
  });
}
