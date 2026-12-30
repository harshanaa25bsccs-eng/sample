class TodoSubtask {
  const TodoSubtask({
    required this.id,
    required this.title,
    this.completed = false,
  });

  final String id;
  final String title;
  final bool completed;

  TodoSubtask copyWith({
    String? title,
    bool? completed,
  }) {
    return TodoSubtask(
      id: id,
      title: title ?? this.title,
      completed: completed ?? this.completed,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'completed': completed,
      };

  factory TodoSubtask.fromJson(Map<String, Object?> json) => TodoSubtask(
        id: json['id']! as String,
        title: json['title']! as String,
        completed: json['completed'] as bool? ?? false,
      );
}

class TodoTask {
  const TodoTask({
    required this.id,
    required this.title,
    required this.createdAt,
    this.dueAt,
    this.category = 'Other',
    this.priority = 'Medium',
    this.completed = false,
    this.repeatWeekday,
    this.repeatIntervalHours,
    this.subtasks = const [],
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime? dueAt;
  final String category;
  final String priority;
  final bool completed;
  final int? repeatWeekday;
  final int? repeatIntervalHours;
  final List<TodoSubtask> subtasks;

  int get completedSubtasksCount =>
      subtasks.where((step) => step.completed).length;

  bool get hasSubtasks => subtasks.isNotEmpty;

  static const List<String> priorities = ['High', 'Medium', 'Low'];

  static int rankPriority(String value) {
    switch (value.toLowerCase()) {
      case 'high':
        return 0;
      case 'low':
        return 2;
      default:
        return 1;
    }
  }

  int get priorityRank => rankPriority(priority);

  TodoTask copyWith({
    String? title,
    DateTime? dueAt,
    String? category,
    String? priority,
    bool? completed,
    int? repeatWeekday,
    int? repeatIntervalHours,
    List<TodoSubtask>? subtasks,
    bool clearDueAt = false,
    bool clearRepeat = false,
  }) {
    return TodoTask(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      dueAt: clearDueAt ? null : dueAt ?? this.dueAt,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      completed: completed ?? this.completed,
      repeatWeekday: clearRepeat ? null : repeatWeekday ?? this.repeatWeekday,
      repeatIntervalHours:
          clearRepeat ? null : repeatIntervalHours ?? this.repeatIntervalHours,
      subtasks: subtasks ?? this.subtasks,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'dueAt': dueAt?.toIso8601String(),
        'category': category,
        'priority': priority,
        'completed': completed,
        'repeatWeekday': repeatWeekday,
        'repeatIntervalHours': repeatIntervalHours,
        'subtasks': subtasks.map((step) => step.toJson()).toList(),
      };

  factory TodoTask.fromJson(Map<String, Object?> json) => TodoTask(
        id: json['id']! as String,
        title: json['title']! as String,
        createdAt: DateTime.parse(json['createdAt']! as String),
        dueAt: json['dueAt'] == null
            ? null
            : DateTime.parse(json['dueAt']! as String),
        category: json['category'] as String? ?? 'Other',
        priority: json['priority'] as String? ?? 'Medium',
        completed: json['completed'] as bool? ?? false,
        repeatWeekday: json['repeatWeekday'] as int?,
        repeatIntervalHours: json['repeatIntervalHours'] as int?,
        subtasks: (json['subtasks'] as List<Object?>? ?? const [])
            .whereType<Map>()
            .map(
              (item) => TodoSubtask.fromJson(
                Map<String, Object?>.from(item),
              ),
            )
            .toList(),
      );
}
