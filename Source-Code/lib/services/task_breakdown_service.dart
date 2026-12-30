import '../models/todo_task.dart';

class TaskBreakdownService {
  const TaskBreakdownService();

  List<TodoSubtask> breakDown(TodoTask task, {bool isTamil = false}) {
    final lower = '${task.title} ${task.category}'.toLowerCase();
    final titles = isTamil ? _tamilSteps(lower) : _englishSteps(lower);

    return List<TodoSubtask>.generate(
      titles.length,
      (index) => TodoSubtask(
        id: '${task.id}-step-${index + 1}',
        title: titles[index],
      ),
    );
  }

  List<String> _englishSteps(String lower) {
    if (_containsAny(lower, [
      'assignment',
      'essay',
      'thesis',
      'project',
      'exam',
      'study',
      'college',
      'presentation',
      'slides',
    ])) {
      return const [
        'Review the requirements and deadline',
        'Gather notes, sources, or materials',
        'Create a simple outline',
        'Complete the first draft or core section',
        'Review, polish, and submit',
      ];
    }

    if (_containsAny(lower, [
      'shopping',
      'groceries',
      'grocery',
      'buy ',
      'shop',
    ])) {
      return const [
        'Check what you already have',
        'Write down the final list and quantities',
        'Visit the store or place the order',
        'Verify items and put them away',
      ];
    }

    if (_containsAny(lower, [
      'meeting',
      'report',
      'proposal',
      'client',
      'office',
      'work',
      'email',
    ])) {
      return const [
        'Define the main goal and key points',
        'Collect the data or documents needed',
        'Draft the agenda or main content',
        'Review details and double-check deadlines',
        'Share the update and note follow-ups',
      ];
    }

    if (_containsAny(lower, [
      'trip',
      'travel',
      'flight',
      'vacation',
      'hotel',
    ])) {
      return const [
        'Confirm dates and budget',
        'Book transport and accommodation',
        'Make a packing checklist',
        'Double-check tickets and documents',
      ];
    }

    if (_containsAny(lower, [
      'clean',
      'organize',
      'organise',
      'declutter',
      'room',
      'kitchen',
      'house',
    ])) {
      return const [
        'Clear out obvious trash and clutter',
        'Sort remaining items by where they belong',
        'Clean the main surfaces',
        'Put everything back neatly',
      ];
    }

    return const [
      'Clarify what "done" looks like',
      'Gather anything you need to start',
      'Complete the first small milestone',
      'Finish the remaining parts',
      'Review and mark the task complete',
    ];
  }

  List<String> _tamilSteps(String lower) {
    if (_containsAny(lower, [
      'assignment',
      'exam',
      'study',
      'college',
      'project',
      'பள்ளி',
      'கல்லூரி',
      'தேர்வு',
    ])) {
      return const [
        'தேவைகள் மற்றும் கடைசி தேதியை சரிபார்க்கவும்',
        'குறிப்புகள் மற்றும் தகவல்களை சேகரிக்கவும்',
        'எளிய திட்டமிடல் (outline) உருவாக்கவும்',
        'முதல் வரைவை அல்லது முக்கிய பகுதியை முடிக்கவும்',
        'சரிபார்த்து சமர்ப்பிக்கவும்',
      ];
    }

    if (_containsAny(lower, ['shopping', 'groceries', 'buy ', 'மளிகை'])) {
      return const [
        'வீட்டில் ஏற்கனவே உள்ள பொருட்களை சரிபார்க்கவும்',
        'தேவையான பொருட்களின் பட்டியலை எழுதவும்',
        'கடைக்குச் சென்று வாங்கவும் அல்லது ஆர்டர் செய்யவும்',
        'பொருட்களை சரிபார்த்து எடுத்து வைக்கவும்',
      ];
    }

    if (_containsAny(lower, ['meeting', 'report', 'work', 'client', 'அலுவலகம்'])) {
      return const [
        'முக்கிய நோக்கம் மற்றும் குறிப்புகளை தீர்மானிக்கவும்',
        'தேவையான ஆவணங்கள் மற்றும் தகவல்களை சேகரிக்கவும்',
        'முதன்மை வரைவு அல்லது நிகழ்ச்சி நிரலை தயாரிக்கவும்',
        'விவரங்களை சரிபார்த்து புதுப்பிப்பை பகிரவும்',
      ];
    }

    return const [
      'முடிவு எப்படி இருக்க வேண்டும் என்பதை தெளிவுபடுத்தவும்',
      'தொடங்க தேவையானவற்றை தயார் செய்யவும்',
      'முதல் சிறிய பகுதியை முடிக்கவும்',
      'மீதமுள்ள பகுதிகளை நிறைவு செய்யவும்',
      'இறுதியாக சரிபார்த்து முடிக்கவும்',
    ];
  }

  bool _containsAny(String text, List<String> values) =>
      values.any((value) => text.contains(value));
}
