import '../models/todo_task.dart';

class ActionPlan {
  const ActionPlan({
    required this.idea,
    required this.category,
    required this.priority,
    required this.goalSummary,
    required this.steps,
  });

  final String idea;
  final String category;
  final String priority;
  final String goalSummary;
  final List<String> steps;

  TodoTask toTask({
    required String id,
    DateTime? createdAt,
    DateTime? dueAt,
  }) {
    return TodoTask(
      id: id,
      title: idea,
      createdAt: createdAt ?? DateTime.now(),
      dueAt: dueAt,
      category: category,
      priority: priority,
      subtasks: List<TodoSubtask>.generate(
        steps.length,
        (index) => TodoSubtask(
          id: '$id-step-${index + 1}',
          title: steps[index],
        ),
      ),
    );
  }
}

class ActionPlanService {
  const ActionPlanService();

  ActionPlan buildPlan(String rawIdea, {bool isTamil = false}) {
    final cleaned = _cleanIdea(rawIdea);
    final idea = cleaned.isEmpty
        ? (isTamil ? 'புதிய திட்டம்' : 'New idea action plan')
        : cleaned;
    final lower = idea.toLowerCase();

    final category = _detectCategory(lower);
    final priority = _detectPriority(lower);
    final steps = isTamil ? _tamilSteps(lower) : _englishSteps(lower);
    final goalSummary = isTamil
        ? '$idea என்பதற்கான ${steps.length}-படி செயல் திட்டம்.'
        : '${steps.length}-step action plan for "$idea".';

    return ActionPlan(
      idea: idea,
      category: category,
      priority: priority,
      goalSummary: goalSummary,
      steps: steps,
    );
  }

  String _cleanIdea(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final withoutPrefix = trimmed
        .replaceFirst(
          RegExp(r'^(?:idea|my idea|goal|plan)\s*[:\-]\s*', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'[.!?]+$'), '')
        .trim();
    if (withoutPrefix.isEmpty) return '';
    return '${withoutPrefix[0].toUpperCase()}${withoutPrefix.substring(1)}';
  }

  String _detectCategory(String lower) {
    if (_containsAny(lower, [
      'study',
      'exam',
      'learn',
      'course',
      'college',
      'assignment',
      'thesis',
      'படி',
      'தேர்வு',
    ])) {
      return 'College';
    }
    if (_containsAny(lower, [
      'app',
      'website',
      'software',
      'startup',
      'business',
      'client',
      'launch',
      'work',
      'product',
      'event',
      'campaign',
      'blog',
      'video',
    ])) {
      return 'Work';
    }
    if (_containsAny(lower, ['buy', 'shop', 'grocer', 'store'])) {
      return 'Shopping';
    }
    if (_containsAny(lower, [
      'fitness',
      'workout',
      'health',
      'habit',
      'run',
      'diet',
      'home',
      'travel',
      'trip',
    ])) {
      return 'Personal';
    }
    return 'Other';
  }

  String _detectPriority(String lower) {
    if (_containsAny(lower, [
      'urgent',
      'important',
      'deadline',
      'launch',
      'exam',
      'asap',
      'critical',
      'முக்கியம்',
    ])) {
      return 'High';
    }
    return 'Medium';
  }

  List<String> _englishSteps(String lower) {
    if (_containsAny(lower, [
      'app',
      'website',
      'software',
      'code',
      'tool',
      'bot',
      'prototype',
    ])) {
      return const [
        'Define the core problem and target users',
        'Sketch the key screens or workflow',
        'Build a minimal working prototype (MVP)',
        'Test it with real use cases and collect feedback',
        'Fix rough edges and ship version 1',
      ];
    }

    if (_containsAny(lower, [
      'startup',
      'business',
      'launch',
      'event',
      'workshop',
      'campaign',
      'product',
    ])) {
      return const [
        'Clarify the audience, goal, and success metric',
        'Estimate budget, tools, and people needed',
        'Set milestone dates leading up to launch',
        'Run a small pilot or soft launch',
        'Review outcomes and plan the next iteration',
      ];
    }

    if (_containsAny(lower, [
      'learn',
      'study',
      'course',
      'exam',
      'skill',
      'language',
    ])) {
      return const [
        'Define a specific target and timeline',
        'Pick 1–2 focused learning resources',
        'Block regular daily practice sessions',
        'Apply what you learn in a small mini-project',
        'Quiz yourself and review weak spots',
      ];
    }

    if (_containsAny(lower, [
      'blog',
      'video',
      'podcast',
      'article',
      'book',
      'write',
      'content',
      'post',
    ])) {
      return const [
        'Pick the main angle and audience takeaway',
        'Gather research notes and examples',
        'Create a tight outline',
        'Produce the first rough draft',
        'Edit, polish, and publish',
      ];
    }

    if (_containsAny(lower, [
      'fitness',
      'workout',
      'run',
      'health',
      'habit',
      'diet',
      'meditat',
    ])) {
      return const [
        'Choose one realistic starting milestone',
        'Lock in specific days and times this week',
        'Prepare your gear or environment ahead of time',
        'Complete your first full week consistently',
        'Review progress and adjust intensity',
      ];
    }

    return const [
      'Clarify the end goal and what "done" looks like',
      'List required resources, skills, or blockers',
      'Define the smallest first win you can do today',
      'Schedule focused blocks for the remaining milestones',
      'Execute, review progress, and refine',
    ];
  }

  List<String> _tamilSteps(String lower) {
    if (_containsAny(lower, ['app', 'website', 'software', 'செயலி'])) {
      return const [
        'முக்கிய பிரச்சனை மற்றும் பயனர்களை வரையறுக்கவும்',
        'அடிப்படை திரைகளை அல்லது செயல்முறையை வரையவும்',
        'சிறிய முதல் மாதிரியை (MVP) உருவாக்கவும்',
        'சோதனை செய்து கருத்துக்களை பெறவும்',
        'மேம்படுத்தி முதல் பதிப்பை வெளியிடவும்',
      ];
    }
    if (_containsAny(lower, ['learn', 'study', 'exam', 'படி', 'தேர்வு'])) {
      return const [
        'தெளிவான இலக்கும் கால அளவும் அமைக்கவும்',
        'சிறந்த 1–2 கற்றல் ஆதாரங்களை தேர்ந்தெடுக்கவும்',
        'தினசரி பயிற்சி நேரத்தை ஒதுக்கவும்',
        'சிறிய பயிற்சி திட்டம் செய்து பழகவும்',
        'பலவீனமான பகுதிகளை மீள்பார்வை செய்யவும்',
      ];
    }
    return const [
      'இறுதி இலக்கை தெளிவாக வரையறுக்கவும்',
      'தேவையான வளங்கள் மற்றும் தடைகளை பட்டியலிடவும்',
      'இன்று செய்யக்கூடிய முதல் சிறிய படியை தொடங்கவும்',
      'மீதமுள்ள பகுதிகளுக்கு நேரம் ஒதுக்கவும்',
      'முன்னேற்றத்தை சரிபார்த்து மேம்படுத்தவும்',
    ];
  }

  bool _containsAny(String text, List<String> values) =>
      values.any((value) => text.contains(value));
}
