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
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime? dueAt;
  final String category;
  final String priority;
  final bool completed;
  final int? repeatWeekday;

  TodoTask copyWith({
    String? title,
    DateTime? dueAt,
    String? category,
    String? priority,
    bool? completed,
    int? repeatWeekday,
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
      );
}
