import '../models/todo_task.dart';

class StudyBlock {
  const StudyBlock({
    required this.id,
    required this.subject,
    required this.start,
    required this.duration,
    required this.type,
  });

  final String id;
  final String subject;
  final DateTime start;
  final Duration duration;
  final String type; // 'study' or 'revision'

  DateTime get end => start.add(duration);
}

class StudyTimetableService {
  StudyTimetableService({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static const _studyKeywords = [
    'study',
    'exam',
    'assignment',
    'class',
    'chapter',
    'lecture',
    'revision',
    'revise',
    'homework',
    'college',
    'quiz',
    'test',
    'lab',
    'project',
    'thesis',
    'math',
    'physics',
    'chemistry',
    'biology',
    'history',
    'english',
    'tamil',
    'science',
    'coding',
    'programming',
    'read',
    'படி',
    'தேர்வு',
    'கல்லூரி',
  ];

  List<StudyBlock> buildTimetable(
    List<TodoTask> tasks, {
    List<String> extraSubjects = const [],
    int days = 7,
    bool isTamil = false,
  }) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final horizonDays = days < 1 ? 7 : days;

    final subjects = _extractSubjects(
      tasks,
      extraSubjects: extraSubjects,
      isTamil: isTamil,
    );

    final blocks = <StudyBlock>[];
    var subjectCursor = 0;

    for (var dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
      final day = today.add(Duration(days: dayOffset));
      var firstStart = DateTime(day.year, day.month, day.day, 16, 0);
      if (dayOffset == 0 && !firstStart.isAfter(now)) {
        final nextHour = DateTime(now.year, now.month, now.day, now.hour + 1);
        final cap = DateTime(day.year, day.month, day.day, 21, 0);
        firstStart = nextHour.isAfter(cap) ? cap : nextHour;
      }

      final firstSubject = subjects[subjectCursor % subjects.length];
      subjectCursor++;
      blocks.add(
        StudyBlock(
          id: 'study-${dayOffset + 1}-1',
          subject: firstSubject,
          start: firstStart,
          duration: const Duration(minutes: 45),
          type: 'study',
        ),
      );

      final secondStart = firstStart.add(const Duration(minutes: 60));
      final secondLimit = DateTime(day.year, day.month, day.day, 22, 30);
      if (!secondStart.isAfter(secondLimit)) {
        final secondSubject = subjects[subjectCursor % subjects.length];
        subjectCursor++;
        blocks.add(
          StudyBlock(
            id: 'study-${dayOffset + 1}-2',
            subject: secondSubject,
            start: secondStart,
            duration: const Duration(minutes: 45),
            type: 'study',
          ),
        );
      }

      // Add a spaced revision block on every odd day and the final day.
      final revisionStart = firstStart.add(const Duration(minutes: 120));
      if ((dayOffset.isOdd || dayOffset == horizonDays - 1) &&
          !revisionStart.isAfter(secondLimit)) {
        blocks.add(
          StudyBlock(
            id: 'study-${dayOffset + 1}-rev',
            subject: firstSubject,
            start: revisionStart,
            duration: const Duration(minutes: 30),
            type: 'revision',
          ),
        );
      }
    }

    return blocks;
  }

  List<TodoTask> toTodoTasks(List<StudyBlock> blocks) {
    final now = _clock();
    return blocks
        .map(
          (block) => TodoTask(
            id: '${block.id}-${block.start.millisecondsSinceEpoch}',
            title: block.type == 'revision'
                ? 'Revise ${block.subject}'
                : 'Study ${block.subject}',
            createdAt: now,
            dueAt: block.start,
            category: 'College',
            priority: block.type == 'revision' ? 'Low' : 'Medium',
          ),
        )
        .toList();
  }

  List<String> _extractSubjects(
    List<TodoTask> tasks, {
    required List<String> extraSubjects,
    required bool isTamil,
  }) {
    final seen = <String>{};
    final result = <String>[];

    void addSubject(String raw) {
      final cleaned = raw.trim().replaceAll(RegExp(r'[.!?]+$'), '').trim();
      if (cleaned.isEmpty) return;
      final key = cleaned.toLowerCase();
      if (seen.add(key)) {
        result.add('${cleaned[0].toUpperCase()}${cleaned.substring(1)}');
      }
    }

    for (final subject in extraSubjects) {
      addSubject(subject);
    }

    final studyTasks = tasks.where((task) {
      if (task.completed) return false;
      if (task.category.toLowerCase() == 'college') return true;
      final lower = task.title.toLowerCase();
      return _studyKeywords.any(lower.contains);
    }).toList()
      ..sort((a, b) {
        final priorityCompare = a.priorityRank.compareTo(b.priorityRank);
        if (priorityCompare != 0) return priorityCompare;
        return a.createdAt.compareTo(b.createdAt);
      });

    for (final task in studyTasks) {
      final cleaned = task.title
          .replaceFirst(
            RegExp(
              r'^(?:study|revise|review|finish|complete|read|prepare\s+for)\s+(?:my\s+|for\s+|the\s+)?',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
      addSubject(cleaned.isEmpty ? task.title : cleaned);
    }

    if (result.isEmpty) {
      return isTamil
          ? const ['முக்கிய பாடம் 1', 'முக்கிய பாடம் 2', 'மீள்பார்வை']
          : const ['Core Subject 1', 'Core Subject 2', 'Practice & Revision'];
    }

    return result;
  }
}
