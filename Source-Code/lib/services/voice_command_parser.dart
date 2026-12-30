import '../models/todo_task.dart';

enum CommandType {
  add,
  delete,
  complete,
  clearCompleted,
  edit,
  list,
  search,
  schedule,
  remindPending,
  breakdown,
  planWeek,
  studyTimetable,
  organizeShopping,
  actionPlan,
  unknown,
}

class ParsedCommand {
  const ParsedCommand({
    required this.type,
    this.title,
    this.target,
    this.dueAt,
    this.priority,
    this.category,
    this.repeatWeekday,
    this.repeatIntervalHours,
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
  final int? repeatIntervalHours;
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

    final startsWithAdd = RegExp(
      r'^(?:please\s+)?(?:add|create|remind\s+me|reminder|schedule\s+a\s+reminder|சேர்|நினைவூட்டு)\b',
      caseSensitive: false,
    ).hasMatch(text);

    if (_containsAny(lower, [
      'clear all completed',
      'clear completed',
      'delete all completed',
      'remove all completed',
      'remove completed tasks',
      'delete completed tasks',
    ])) {
      return const ParsedCommand(type: CommandType.clearCompleted);
    }
    if (_containsAny(lower, ['what is pending', 'show pending', 'pending tasks', 'நிலுவையில்'])) {
      return const ParsedCommand(type: CommandType.list, filter: 'pending');
    }
    if (_containsAny(lower, [
      'how many tasks are remaining',
      'how many tasks left',
      'tasks are remaining',
      'remaining tasks',
      'how many pending',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'remaining_count');
    }
    if (_containsAny(lower, [
      'next upcoming task',
      'upcoming task',
      'what is my next task',
      "what's my next task",
      'what is next',
      "what's next",
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'next_upcoming');
    }
    if (_containsAny(lower, [
      'read all my reminders',
      'read my reminders',
      'read reminders aloud',
      'read aloud my reminders',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'read_reminders');
    }
    if (_containsAny(lower, ['completed tasks', 'show completed', 'நிறைவு செய்த']) &&
        !_containsAny(lower, ['give me a summary', 'summary'])) {
      return const ParsedCommand(type: CommandType.list, filter: 'completed');
    }
    if (_containsAny(lower, ['weekly summary', 'week summary', 'weekly progress'])) {
      return const ParsedCommand(type: CommandType.list, filter: 'week');
    }
    if (_containsAny(lower, [
      'daily summary',
      "today's summary",
      'give me a summary',
      'daily progress',
      "today's progress",
      'progress today',
      'track my daily progress',
      'track daily progress',
      'how am i doing today',
      "how's my day going",
      'இன்றைய முன்னேற்றம்',
      'தினசரி முன்னேற்றம்',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'daily_summary');
    }
    if (_containsAny(lower, [
      'study timetable',
      'study schedule',
      'study plan',
      'படிப்பு அட்டவணை',
      'படிப்பு நேர அட்டவணை',
    ])) {
      final match = RegExp(
        r'(?:for|covering|with)\s+(.+)$',
        caseSensitive: false,
      ).firstMatch(text);
      final query = match?.group(1)?.replaceAll(RegExp(r'[.!?]+$'), '').trim();
      return ParsedCommand(
        type: CommandType.studyTimetable,
        query: (query == null || query.isEmpty) ? null : query,
      );
    }
    if (_containsAny(lower, [
      'action plan',
      'action plans',
      'into an action plan',
      'into action plans',
      'turn my idea',
      'turn my ideas',
      'செயல் திட்டம்',
      'திட்டமாக மாற்று',
    ])) {
      final query = _extractActionPlanIdea(text);
      return ParsedCommand(type: CommandType.actionPlan, query: query);
    }
    if (_containsAny(lower, [
      'organize my shopping',
      'organise my shopping',
      'organize shopping',
      'organise shopping',
      'sort my shopping',
      'group my shopping',
      'categorize my shopping',
      'categorise my shopping',
      'show my shopping list',
      'organize groceries',
      'organise groceries',
      'மளிகை பட்டியலை ஒழுங்குபடுத்து',
      'ஷாப்பிங் பட்டியல்',
    ])) {
      return const ParsedCommand(
        type: CommandType.organizeShopping,
        filter: 'shopping',
      );
    }
    if (!startsWithAdd &&
        _containsAny(lower, [
          'plan my entire week',
          'plan my week',
          'plan this week',
          'plan the week',
          'schedule my week',
          'schedule my entire week',
          'schedule this week',
          'organize my week',
          'organise my week',
          'weekly plan',
          'auto-schedule my week',
          'auto schedule my week',
          'இந்த வாரத்தை திட்டமிடு',
          'வாரம் முழுதும் திட்டமிடு',
          'வார திட்டம்',
        ])) {
      return const ParsedCommand(type: CommandType.planWeek, filter: 'week');
    }
    if (_containsAny(lower, [
      'into smaller steps',
      'into steps',
      'break down',
      'split into',
      'subtasks for',
      'create steps for',
      'smaller steps',
      'சிறிய படிகளாக பிரி',
      'படிகளாக பிரி',
    ])) {
      final target = _extractBreakdownTarget(text);
      return ParsedCommand(type: CommandType.breakdown, target: target);
    }
    if (_containsAny(lower, [
      'reminders for pending',
      'reminders for my pending',
      'reminders for all pending',
      'remind me about pending',
      'remind me about all pending',
      'remind me about my pending',
      'remind pending tasks',
      'reminder for pending',
      'நிலுவை பணிகளுக்கு நினைவூட்டு',
      'நிலுவையில் உள்ள பணிகளுக்கு நினைவூட்டல்',
    ])) {
      return const ParsedCommand(type: CommandType.remindPending, filter: 'pending');
    }
    if (_containsAny(lower, [
      'schedule my tasks for today',
      'schedule tasks for today',
      "schedule today's tasks",
      'schedule my day',
      'plan my day',
      'plan my tasks for today',
      'organize my day',
      'organise my day',
      'auto schedule',
      'auto-schedule',
      'build my schedule',
      'make a schedule for today',
      "create today's schedule",
      'இன்று திட்டமிடு',
      'இன்றைய அட்டவணையை உருவாக்கு',
    ])) {
      return const ParsedCommand(type: CommandType.schedule, filter: 'today');
    }
    if (_containsAny(lower, [
      'prioritize my tasks',
      'prioritise my tasks',
      'prioritize tasks',
      'prioritise tasks',
      'sort by priority',
      'sort by importance',
      'sort tasks by priority',
      'sort tasks by importance',
      'order by priority',
      'order by importance',
      'rank my tasks',
      'by importance',
      'most important tasks',
      'முக்கியத்துவம்',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'by_priority');
    }
    if (_containsAny(lower, [
      'high priority tasks',
      'show high priority',
      'urgent tasks',
      'important tasks',
      'critical tasks',
      'top priority tasks',
      'அதிக முக்கியத்துவம்',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'priority_high');
    }
    if (_containsAny(lower, [
      'medium priority tasks',
      'show medium priority',
      'normal priority tasks',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'priority_medium');
    }
    if (_containsAny(lower, [
      'low priority tasks',
      'show low priority',
      'minor tasks',
    ])) {
      return const ParsedCommand(type: CommandType.list, filter: 'priority_low');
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
      'what tasks do i have',
      'tasks do i have today',
      'tasks for today',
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

    final priorityEditMatch = RegExp(
      r'^(?:set|change|update|make|mark|prioritize|prioritise|மாற்று)\s+(?:the\s+|my\s+)?(.+?)\s+(?:priority\s+(?:to|as)\s+|to\s+|as\s+)?(top\s+priority|(?:high|medium|low|normal|moderate|minor)(?:\s+priority)?|urgent|critical|important|முக்கியம்)\.?$',
      caseSensitive: false,
    ).firstMatch(text);
    if (priorityEditMatch != null) {
      final rawTarget = priorityEditMatch.group(1)!
          .replaceFirst(RegExp(r'\s+priority$', caseSensitive: false), '');
      final target = _trimTaskPhrase(rawTarget);
      final priority = _priority(priorityEditMatch.group(2)!.toLowerCase());
      if (target.isNotEmpty && priority != null) {
        return ParsedCommand(
          type: CommandType.edit,
          target: target,
          priority: priority,
        );
      }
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

    if (!startsWithAdd &&
        _containsAny(lower, [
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

    final isScheduleNew = RegExp(
      r'^(?:please\s+)?schedule\s+(?:a|an)\s+',
      caseSensitive: false,
    ).hasMatch(text);
    final hasAddIntent = startsWithAdd ||
        isScheduleNew ||
        _containsAny(lower, [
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
          r'^(?:please\s+)?(?:add|create)\s+(?:a\s+|an\s+)?(?:new\s+)?(?:(?:urgent|important|critical|high|medium|low|priority)\s+)?(?:(?:task|todo)\s*)?(?:to|:)?\s*',
          caseSensitive: false,
        ),
        '',
      );
      title = title.replaceFirst(
        RegExp(
          r'^(?:please\s+)?schedule\s+(?:a\s+|an\s+)?(?:reminder\s+to|new\s+)?\s*',
          caseSensitive: false,
        ),
        '',
      );
      title = title.replaceFirst(
        RegExp(r'^(?:remind me(?:\s+every\s+\w+)?\s+to|remind me|reminder to|சேர்|நினைவூட்டு)\s*',
            caseSensitive: false),
        '',
      );
      title = title.replaceAll(
        RegExp(
          r'\bto\s+(?:my|the)\s+(?:task\s+list|daily\s+routine|routine|list)\b',
          caseSensitive: false,
        ),
        ' ',
      );
      title = title.replaceAll(
        RegExp(
          r'\bon\s+(?:january|february|march|april|may|june|july|august|september|october|november|december|jan|feb|mar|apr|jun|jul|aug|sep|sept|oct|nov|dec)\s+\d{1,2}\b',
          caseSensitive: false,
        ),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:tomorrow|today|tonight|at\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)?|on\s+\w+)\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:with\s+)?(?:high|medium|low|top)\s+priority\b', caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:high|medium|low|urgent|critical|important|priority)\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\bevery\s+(?:\d+|one|two|three|four|five|six|twelve)\s+hours?\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:every\s+day|daily|every\s+hour|hourly)\b',
            caseSensitive: false),
        ' ',
      );
      title = title.replaceAll(
        RegExp(r'\b(?:every|each|next|by|on)\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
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
        repeatIntervalHours: _recurrenceIntervalHours(lower),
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
      const months = <String, int>{
        'january': 1,
        'jan': 1,
        'february': 2,
        'feb': 2,
        'march': 3,
        'mar': 3,
        'april': 4,
        'apr': 4,
        'may': 5,
        'june': 6,
        'jun': 6,
        'july': 7,
        'jul': 7,
        'august': 8,
        'aug': 8,
        'september': 9,
        'sep': 9,
        'sept': 9,
        'october': 10,
        'oct': 10,
        'november': 11,
        'nov': 11,
        'december': 12,
        'dec': 12,
      };
      final monthMatch = RegExp(
        r'\b(january|february|march|april|may|june|july|august|september|october|november|december|jan|feb|mar|apr|jun|jul|aug|sep|sept|oct|nov|dec)\s+(\d{1,2})\b',
        caseSensitive: false,
      ).firstMatch(lower);
      if (monthMatch != null) {
        final month = months[monthMatch.group(1)!]!;
        final dom = int.parse(monthMatch.group(2)!);
        var year = now.year;
        final candidate = DateTime(year, month, dom);
        final todayStart = DateTime(now.year, now.month, now.day);
        if (candidate.isBefore(todayStart)) year++;
        day = DateTime(year, month, dom);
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
    if (lower.contains('முக்கியம்') ||
        RegExp(r'\b(?:high|urgent|critical|important|top\s+priority|priority\s+task)\b')
            .hasMatch(lower)) {
      return 'High';
    }
    if (RegExp(r'\b(?:medium|normal|moderate)\b').hasMatch(lower)) {
      return 'Medium';
    }
    if (RegExp(r'\b(?:low|minor)\b').hasMatch(lower)) {
      return 'Low';
    }
    return null;
  }

  int? _recurrenceIntervalHours(String lower) {
    if (_containsAny(lower, ['every day', 'daily'])) return 24;
    if (_containsAny(lower, ['every hour', 'hourly'])) return 1;
    final numeric =
        RegExp(r'\bevery\s+(\d+)\s+hours?\b').firstMatch(lower);
    if (numeric != null) return int.tryParse(numeric.group(1)!);
    const wordNumbers = <String, int>{
      'one': 1,
      'two': 2,
      'three': 3,
      'four': 4,
      'five': 5,
      'six': 6,
      'twelve': 12,
    };
    for (final entry in wordNumbers.entries) {
      if (RegExp('\\bevery\\s+${entry.key}\\s+hours?\\b').hasMatch(lower)) {
        return entry.value;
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

  String? _extractActionPlanIdea(String text) {
    final colonMatch = RegExp(r':\s*(.+)$').firstMatch(text);
    if (colonMatch != null) {
      final candidate =
          colonMatch.group(1)!.replaceAll(RegExp(r'[.!?]+$'), '').trim();
      if (candidate.isNotEmpty) return candidate;
    }

    final forMatch = RegExp(
      r'action\s+plans?\s+(?:for|to|about|on)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (forMatch != null) {
      final candidate =
          forMatch.group(1)!.replaceAll(RegExp(r'[.!?]+$'), '').trim();
      if (candidate.isNotEmpty) return candidate;
    }

    return null;
  }

  String? _extractBreakdownTarget(String text) {
    final cleaned = text
        .replaceAll(
          RegExp(
            r'\b(?:into\s+(?:smaller\s+)?steps|smaller\s+steps|சிறிய\s+படிகளாக\s+பிரி|படிகளாக\s+பிரி)\b',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(
            r'^(?:please\s+)?(?:break\s+down|break|split|create\s+steps\s+for|make\s+steps\s+for|subtasks\s+for)\s*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(r'^(?:my|the|a|big)\s+', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'[.!?]+$'), '')
        .trim();
    final lower = cleaned.toLowerCase();
    if (cleaned.isEmpty ||
        lower == 'tasks' ||
        lower == 'task' ||
        lower == 'big tasks' ||
        lower == 'big task' ||
        lower == 'my tasks' ||
        lower == 'my big tasks') {
      return null;
    }
    return _trimTaskPhrase(cleaned);
  }

  String _trimTaskPhrase(String value) => value
      .replaceAll(RegExp(r'[.!?]+$'), '')
      .replaceFirst(
        RegExp(r"^(?:my|the|task|today's|tomorrow's)\s+", caseSensitive: false),
        '',
      )
      .replaceFirst(RegExp(r'\s+task$', caseSensitive: false), '')
      .trim();

  bool _containsAny(String text, List<String> values) =>
      values.any((value) => text.contains(value));

  String _capitalize(String value) => value.isEmpty
      ? value
      : '${value[0].toUpperCase()}${value.substring(1)}';
}
