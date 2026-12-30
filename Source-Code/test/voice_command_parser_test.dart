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

  test('prioritizes and filters tasks by importance', () {
    expect(
      parser.parse('Prioritize my tasks by importance').filter,
      'by_priority',
    );
    expect(parser.parse('Sort tasks by priority').filter, 'by_priority');
    expect(parser.parse('Show high priority tasks').filter, 'priority_high');
    expect(parser.parse('Show low priority tasks').filter, 'priority_low');
    expect(parser.parse('முக்கியத்துவம்').filter, 'by_priority');
  });

  test('updates a task priority without confusing it with completion', () {
    final high = parser.parse('Set my assignment to high priority');
    expect(high.type, CommandType.edit);
    expect(high.target, 'assignment');
    expect(high.priority, 'High');

    final urgent = parser.parse('Make meeting urgent');
    expect(urgent.type, CommandType.edit);
    expect(urgent.target, 'meeting');
    expect(urgent.priority, 'High');

    final low = parser.parse('Mark groceries as low priority');
    expect(low.type, CommandType.edit);
    expect(low.target, 'groceries');
    expect(low.priority, 'Low');
  });

  test('recognizes commands to schedule tasks for today', () {
    expect(
      parser.parse('Schedule my tasks for today').type,
      CommandType.schedule,
    );
    expect(parser.parse('Plan my day').type, CommandType.schedule);
    expect(parser.parse('இன்று திட்டமிடு').type, CommandType.schedule);
    expect(parser.parse('What are my tasks today?').filter, 'today');
  });

  test('recognizes commands to create reminders for pending tasks', () {
    expect(
      parser.parse('Create reminders for pending tasks').type,
      CommandType.remindPending,
    );
    expect(
      parser.parse('Set reminders for all pending tasks').type,
      CommandType.remindPending,
    );
    expect(
      parser.parse('Remind me about pending tasks').type,
      CommandType.remindPending,
    );
    expect(
      parser.parse('நிலுவை பணிகளுக்கு நினைவூட்டு').type,
      CommandType.remindPending,
    );
  });

  test('recognizes commands to break big tasks into smaller steps', () {
    final generic = parser.parse('Break big tasks into smaller steps');
    expect(generic.type, CommandType.breakdown);
    expect(generic.target, isNull);

    final targeted = parser.parse('Break down my assignment into smaller steps');
    expect(targeted.type, CommandType.breakdown);
    expect(targeted.target, 'assignment');

    final createSteps = parser.parse('Create steps for project');
    expect(createSteps.type, CommandType.breakdown);
    expect(createSteps.target, 'project');

    expect(
      parser.parse('சிறிய படிகளாக பிரி').type,
      CommandType.breakdown,
    );
  });

  test('recognizes commands to plan the entire week without clashing with summaries', () {
    expect(parser.parse('Plan my entire week').type, CommandType.planWeek);
    expect(parser.parse('Schedule my week').type, CommandType.planWeek);
    expect(parser.parse('இந்த வாரத்தை திட்டமிடு').type, CommandType.planWeek);
    expect(parser.parse('Give me a weekly summary').type, CommandType.list);
    expect(parser.parse('Give me a weekly summary').filter, 'week');
  });

  test('recognizes commands to create a study timetable with optional subjects', () {
    final plain = parser.parse('Create a study timetable');
    expect(plain.type, CommandType.studyTimetable);
    expect(plain.query, isNull);

    final withSubjects = parser.parse(
      'Create a study timetable for Math, Physics, and Chemistry',
    );
    expect(withSubjects.type, CommandType.studyTimetable);
    expect(withSubjects.query, 'Math, Physics, and Chemistry');

    expect(parser.parse('Create a study plan').type, CommandType.studyTimetable);
    expect(parser.parse('படிப்பு அட்டவணை').type, CommandType.studyTimetable);
  });

  test('recognizes commands to track daily progress', () {
    expect(
      parser.parse('Track my daily progress').filter,
      'daily_summary',
    );
    expect(
      parser.parse("Show today's progress").filter,
      'daily_summary',
    );
    expect(
      parser.parse('How am I doing today?').filter,
      'daily_summary',
    );
    expect(
      parser.parse('இன்றைய முன்னேற்றம்').filter,
      'daily_summary',
    );
  });

  test('recognizes commands to organize the shopping list', () {
    expect(
      parser.parse('Organize my shopping list').type,
      CommandType.organizeShopping,
    );
    expect(
      parser.parse('Group my shopping list').type,
      CommandType.organizeShopping,
    );
    expect(
      parser.parse('மளிகை பட்டியலை ஒழுங்குபடுத்து').type,
      CommandType.organizeShopping,
    );
  });

  test('recognizes commands to turn ideas into action plans', () {
    final generic = parser.parse('Turn my ideas into action plans');
    expect(generic.type, CommandType.actionPlan);
    expect(generic.query, isNull);

    final colon =
        parser.parse('Turn my idea into an action plan: build a fitness app');
    expect(colon.type, CommandType.actionPlan);
    expect(colon.query, 'build a fitness app');

    final forIdea = parser.parse('Create an action plan for learning Flutter');
    expect(forIdea.type, CommandType.actionPlan);
    expect(forIdea.query, 'learning Flutter');

    expect(parser.parse('செயல் திட்டம்').type, CommandType.actionPlan);
  });

  test('parses all 25 core voice commands accurately', () {
    // 1. Create tasks
    final c1 = parser.parse('Remind me to wake up at 6 AM tomorrow.');
    expect(c1.type, CommandType.add);
    expect(c1.title, 'Wake up');
    expect(c1.dueAt, DateTime(2026, 12, 29, 6));

    final c2 = parser.parse('Add a task to complete my college assignment.');
    expect(c2.type, CommandType.add);
    expect(c2.title, 'Complete my college assignment');
    expect(c2.category, 'College');

    final c3 = parser.parse('Remind me to drink water every two hours.');
    expect(c3.type, CommandType.add);
    expect(c3.title, 'Drink water');
    expect(c3.repeatIntervalHours, 2);

    final c4 = parser.parse('Add buy groceries to my task list.');
    expect(c4.type, CommandType.add);
    expect(c4.title, 'Buy groceries');
    expect(c4.category, 'Shopping');

    final c5 = parser.parse('Create a task to study Python at 7 PM.');
    expect(c5.type, CommandType.add);
    expect(c5.title, 'Study Python');
    expect(c5.dueAt, DateTime(2026, 12, 28, 19));

    // 2. Schedule tasks
    final c6 = parser.parse('Schedule a meeting tomorrow at 10 AM.');
    expect(c6.type, CommandType.add);
    expect(c6.title, 'Meeting');
    expect(c6.dueAt, DateTime(2026, 12, 29, 10));

    final c7 = parser.parse('Remind me to call my friend at 5 PM.');
    expect(c7.type, CommandType.add);
    expect(c7.title, 'Call my friend');
    expect(c7.dueAt, DateTime(2026, 12, 28, 17));

    final c8 = parser.parse('Add exercise to my daily routine at 6 AM.');
    expect(c8.type, CommandType.add);
    expect(c8.title, 'Exercise');
    expect(c8.dueAt, DateTime(2026, 12, 28, 6));

    final c9 = parser.parse('Remind me to pay my college fees on January 5.');
    expect(c9.type, CommandType.add);
    expect(c9.title, 'Pay my college fees');
    expect(c9.dueAt, DateTime(2027, 1, 5, 9));

    final c10 = parser.parse('Schedule a reminder to submit my project next Monday.');
    expect(c10.type, CommandType.add);
    expect(c10.title, 'Submit my project');
    expect(c10.dueAt, DateTime(2027, 1, 4, 9));

    // 3. Manage tasks
    expect(parser.parse('Show me all my pending tasks.').filter, 'pending');
    expect(parser.parse('What tasks do I have for today?').filter, 'today');

    final c13 = parser.parse('Move my Python study task to 8 PM.');
    expect(c13.type, CommandType.edit);
    expect(c13.target, 'Python study');
    expect(c13.dueAt, DateTime(2026, 12, 28, 20));

    final c14 = parser.parse('Change my assignment deadline to Friday.');
    expect(c14.type, CommandType.edit);
    expect(c14.target, 'assignment');
    expect(c14.dueAt, DateTime(2027, 1, 1, 9));

    final c15 = parser.parse('Delete my grocery shopping task.');
    expect(c15.type, CommandType.delete);
    expect(c15.target, 'grocery shopping');

    // 4. Complete tasks
    final c16 = parser.parse('Mark my assignment as completed.');
    expect(c16.type, CommandType.complete);
    expect(c16.target, 'assignment');

    final c17 = parser.parse("Mark today's exercise task as done.");
    expect(c17.type, CommandType.complete);
    expect(c17.target, 'exercise');

    expect(parser.parse('Show me my completed tasks.').filter, 'completed');
    expect(parser.parse('How many tasks are remaining?').filter, 'remaining_count');
    expect(parser.parse('Clear all completed tasks.').type, CommandType.clearCompleted);

    // 5. Smart voice commands
    expect(parser.parse('What is my next upcoming task?').filter, 'next_upcoming');
    expect(parser.parse('Read all my reminders aloud.').filter, 'read_reminders');

    final c23 = parser.parse('Create a priority task to finish my project today.');
    expect(c23.type, CommandType.add);
    expect(c23.title, 'Finish my project');
    expect(c23.priority, 'High');
    expect(c23.dueAt, DateTime(2026, 12, 28, 9));

    final c24 = parser.parse('Remind me every Sunday to plan my week.');
    expect(c24.type, CommandType.add);
    expect(c24.title, 'Plan my week');
    expect(c24.repeatWeekday, DateTime.sunday);

    expect(
      parser.parse('I have completed all my tasks for today. Give me a summary.').filter,
      'daily_summary',
    );
  });
}
