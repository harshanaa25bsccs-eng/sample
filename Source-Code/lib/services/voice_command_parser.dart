import '../models/todo_task.dart';

enum CommandType { add, delete, complete, edit, list, search, unknown }

class ParsedCommand {
  const ParsedCommand({
    required this.type,
    this.title,
    this.target,
    this.dueAt,
    this.priority,
    this.category,
    this.repeatWeekday,
    this.filter,
    this.query,
  });

  final CommandType type;
  final String? title;
  final String? target;
  final DateTime? dueAt;
  final String? priority;
  final String? category;
  final int? repeatWeekday;
  final String? filter;
  final String? query;
}

class VoiceCommandParser {
  VoiceCommandParser({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  ParsedCommand parse(String input) {
    final text = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    final lower = text.toLowerCase();
    if (text.isEmpty) return const ParsedCommand(type: CommandType.unknown);

    if (_containsAny(lower, ['what is pending', 'show pending', 'pending tasks', 'நிலுவையில்'])) {
      return const ParsedCommand(type: CommandType.list, filter: 'pending');
    }
    if (_containsAny(lower, ['completed tasks', 'show completed', 'நிறைவு செய்த'])) {
      return const ParsedCommand(type: CommandType.list, filter: 'completed');
    }
    if (_containsAny(lower, ['weekly summary', 'week summary', 'weekly progress'])) {
      return const ParsedCommand(type: CommandType.list, filter: 'week');
    }
    if (_containsAny(lower, ['daily summary', "today's summary"])) {
      return const ParsedCommand(type: CommandType.list, filter: 'daily_summary');
    }
    if (_containsAny(lower, ['tomorrow', 'நாளை']) &&
        _containsAny(lower, ['schedule', 'tasks', 'what', 'show', 'list'])) {
      return ParsedCommand(
        type: CommandType.list,
        filter: 'tomorrow',
        dueAt: _dateTime(text),
      );
    }
    if (_containsAny(lower, [
      'what are my tasks',
      "what's on my",
      'show today',
      "today's tasks",
      'list my tasks',
      'read my tasks',
      'என் பணிகள்',
      'காட்டு',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'today');
    }

    if (_containsAny(lower, ['search', 'find', 'look for', 'தேடு'])) {
      final query = text
          .replaceFirst(
            RegExp(r'^(?:search\s+for|search|find|look for|தேடு)\s*',
                caseSensitive: false),
            '',
          )
          .trim();
      return ParsedCommand(type: CommandType.search, query: query);
    }

    final editMatch = RegExp(
      r'^(?:change|update|move|reschedule|மாற்று)\s+(?:my\s+)?(.+?)\s+(?:deadline|due date|date|to|on|by)\s+(?:to\s+)?(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (editMatch != null) {
      final target = _trimTaskPhrase(editMatch.group(1)!);
      final newDate = _dateTime(editMatch.group(2)!);
      return ParsedCommand(
        type: CommandType.edit,
        target: target,
        dueAt: newDate,
      );
    }
    final setTimeMatch = RegExp(
      r'^(?:set|schedule)\s+(?:the\s+)?(.+?)\s+(?:at|for)\s+(\d{1,2}(?::\d{2})?\s*(?:am|pm))$',
      caseSensitive: false,
    ).firstMatch(text);
    if (setTimeMatch != null) {
      return ParsedCommand(
        type: CommandType.edit,
        target: _trimTaskPhrase(setTimeMatch.group(1)!),
        dueAt: _dateTime(setTimeMatch.group(2)!),
      );
    }

    if (_containsAny(lower, [
      'delete',
      'remove',
      'cancel task',
      'நீக்கு',
    ])) {
      return ParsedCommand(
        type: CommandType.delete,
        target: _extractTarget(text, ['delete', 'remove', 'cancel task', 'நீக்கு']),
      );
    }

    if (_containsAny(lower, [
      'mark',
      'complete',
      'finish',
      'done',
      'முடிந்தது',
    ])) {
      return ParsedCommand(
        type: CommandType.complete,
        target: _extractTarget(
          text,
          ['mark', 'complete', 'finish', 'done', 'முடிந்தது'],
        ),
      );
    }

    final hasAddIntent = _containsAny(lower, [
      'add',
      'create',
      'remind me',
      'reminder',
      'சேர்',
      'நினைவூட்டு',
    ]);
    if (hasAddIntent) {
      var title = text;
      title = title.replaceFirst(
        RegExp(
          r'^(?:please\s+)?(?:add|create)\s+(?:a\s+)?(?:new\s+)?(?:(?:task|todo)\s*)?(?:to|:)?\s*',
          caseSensitive: false,
        ),
        '',
      );
      title = title.replaceFirst(
        RegExp(r'^(?:remind me to|remind me|reminder to|சேர்|நினைவூட்டு)\s*', caseSensitive: false),
        '',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:tomorrow|today|tonight|at\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)?|on\s+\w+)\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:with\s+)?(?:high|medium|low)\s+priority\b', caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(RegExp(r'\b(?:high|medium|low)\b', caseSensitive: false), ' ');
      title = title.replaceAll(
        RegExp(r'\b(?:every|each)\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:by|on)\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(RegExp(r'(?:tomorrow|today|இன்று|நாளை)'), ' ');
      title = title.replaceAll(RegExp(r'\s+'), ' ').trim();
      title = title.replaceAll(RegExp(r'[.!?]+$'), '').trim();
      if (title.isEmpty || title.toLowerCase() == 'me') title = 'Reminder';

      return ParsedCommand(
        type: CommandType.add,
        title: _capitalize(title),
        dueAt: _dateTime(text),
        priority: _priority(lower),
        category: _category(lower),
        repeatWeekday: _recurrenceWeekday(lower),
      );
    }

    return const ParsedCommand(type: CommandType.unknown);
  }

  DateTime? _dateTime(String text) {
    final lower = text.toLowerCase();
    final now = _clock();
    DateTime? day;
    if (lower.contains('tomorrow') || lower.contains('நாளை')) {
      day = DateTime(now.year, now.month, now.day + 1);
    } else if (lower.contains('today') || lower.contains('tonight') || lower.contains('இன்று')) {
      day = DateTime(now.year, now.month, now.day);
    } else {
      final weekdays = <String, int>{
        'monday': DateTime.monday,
        'tuesday': DateTime.tuesday,
        'wednesday': DateTime.wednesday,
        'thursday': DateTime.thursday,
        'friday': DateTime.friday,
        'saturday': DateTime.saturday,
        'sunday': DateTime.sunday,
      };
      for (final entry in weekdays.entries) {
        if (RegExp('\\b${entry.key}\\b').hasMatch(lower)) {
          var daysAhead = (entry.value - now.weekday) % 7;
          if (daysAhead == 0) daysAhead = 7;
          day = DateTime(now.year, now.month, now.day + daysAhead);
          break;
        }
      }
      final numericDate = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b').firstMatch(text);
      if (numericDate != null) {
        day = DateTime(
          int.parse(numericDate.group(1)!),
          int.parse(numericDate.group(2)!),
          int.parse(numericDate.group(3)!),
        );
      }
    }

    final time = RegExp(r'\b(?:at\s*)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b',
            caseSensitive: false)
        .firstMatch(text);
    if (day == null && time == null) return null;
    day ??= DateTime(now.year, now.month, now.day);
    if (time == null) return DateTime(day.year, day.month, day.day, 9);

    var hour = int.parse(time.group(1)!);
    final minute = int.parse(time.group(2) ?? '0');
    final meridiem = time.group(3)!.toLowerCase();
    if (hour < 1 || hour > 12 || minute > 59) return day;
    if (meridiem == 'pm' && hour != 12) hour += 12;
    if (meridiem == 'am' && hour == 12) hour = 0;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  String? _priority(String lower) {
    for (final level in ['high', 'medium', 'low']) {
      if (RegExp('\\b$level\\b').hasMatch(lower)) {
        return '${level[0].toUpperCase()}${level.substring(1)}';
      }
    }
    return null;
  }

  String _category(String lower) {
    if (_containsAny(lower, ['shopping', 'buy ', 'groceries', 'shop'])) return 'Shopping';
    if (_containsAny(lower, ['college', 'assignment', 'class', 'study', 'exam'])) return 'College';
    if (_containsAny(lower, ['work', 'meeting', 'office', 'client'])) return 'Work';
    if (_containsAny(lower, ['personal', 'home', 'doctor', 'family'])) return 'Personal';
    return 'Other';
  }

  int? _recurrenceWeekday(String lower) {
    if (!_containsAny(lower, ['every', 'each', 'ஒவ்வொரு'])) return null;
    const weekdays = {
      'monday': DateTime.monday,
      'tuesday': DateTime.tuesday,
      'wednesday': DateTime.wednesday,
      'thursday': DateTime.thursday,
      'friday': DateTime.friday,
      'saturday': DateTime.saturday,
      'sunday': DateTime.sunday,
    };
    for (final entry in weekdays.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return null;
  }

  String? _extractTarget(String text, List<String> verbs) {
    var target = text;
    for (final verb in verbs) {
      target = target.replaceFirst(
        RegExp('^${RegExp.escape(verb)}\\s+', caseSensitive: false),
        '',
      );
    }
    target = target.replaceFirst(
      RegExp(r'^(?:my|the|task)\s+', caseSensitive: false),
      '',
    );
    target = target.replaceFirst(
      RegExp(r'\s+(?:as\s+)?(?:completed|complete|done)$', caseSensitive: false),
      '',
    );
    target = target.replaceFirst(RegExp(r'\s+task$', caseSensitive: false), '');
    return _trimTaskPhrase(target);
  }

  String _trimTaskPhrase(String value) => value
      .replaceFirst(RegExp(r'^(?:my|the|task)\s+', caseSensitive: false), '')
      .replaceAll(RegExp(r'[.!?]+$'), '')
      .trim();

  bool _containsAny(String text, List<String> values) =>
      values.any((value) => text.contains(value));

  String _capitalize(String value) => value.isEmpty
      ? value
      : '${value[0].toUpperCase()}${value.substring(1)}';
}
