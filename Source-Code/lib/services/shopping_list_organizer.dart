import '../models/todo_task.dart';

class OrganizedShoppingItem {
  const OrganizedShoppingItem({
    required this.taskId,
    required this.name,
    required this.aisle,
    required this.priority,
    this.completed = false,
  });

  final String taskId;
  final String name;
  final String aisle;
  final String priority;
  final bool completed;
}

class ShoppingGroup {
  const ShoppingGroup({
    required this.aisle,
    required this.items,
  });

  final String aisle;
  final List<OrganizedShoppingItem> items;
}

class ShoppingListOrganizer {
  const ShoppingListOrganizer();

  static const List<String> _aisleOrder = [
    'Produce',
    'Dairy & Eggs',
    'Bakery & Grains',
    'Protein',
    'Pantry & Essentials',
    'Beverages',
    'Household & Personal Care',
    'Other',
  ];

  static const Map<String, List<String>> _aisleKeywords = {
    'Produce': [
      'apple',
      'banana',
      'orange',
      'mango',
      'grape',
      'berry',
      'fruit',
      'tomato',
      'onion',
      'potato',
      'carrot',
      'spinach',
      'greens',
      'vegetable',
      'veggie',
      'broccoli',
      'cucumber',
      'pepper',
      'lemon',
      'garlic',
      'ginger',
      'coriander',
      'lettuce',
      'தக்காளி',
      'வெங்காயம்',
      'பழம்',
      'காய்கறி',
    ],
    'Dairy & Eggs': [
      'milk',
      'cheese',
      'butter',
      'yogurt',
      'curd',
      'paneer',
      'cream',
      'egg',
      'ghee',
      'பால்',
      'முட்டை',
      'தயிர்',
      'வெண்ணெய்',
    ],
    'Bakery & Grains': [
      'bread',
      'bun',
      'bagel',
      'rice',
      'flour',
      'atta',
      'oat',
      'pasta',
      'noodle',
      'cereal',
      'biscuit',
      'cookie',
      'cake',
      'wheat',
      'அரிசி',
      'கோதுமை',
      'ரொட்டி',
    ],
    'Protein': [
      'chicken',
      'fish',
      'meat',
      'beef',
      'mutton',
      'prawn',
      'shrimp',
      'tofu',
      'lentil',
      'dal',
      'bean',
      'chickpea',
      'பருப்பு',
      'மீன்',
      'கோழி',
    ],
    'Beverages': [
      'coffee',
      'tea',
      'juice',
      'water',
      'soda',
      'drink',
      'cola',
      'காபி',
      'தேநீர்',
      'தண்ணீர்',
    ],
    'Household & Personal Care': [
      'soap',
      'shampoo',
      'toothpaste',
      'toothbrush',
      'detergent',
      'tissue',
      'paper',
      'cleaner',
      'dishwash',
      'sponge',
      'sanitiz',
      'lotion',
      'deodorant',
      'razor',
      'trash bag',
      'சோப்பு',
      'ஷாம்பூ',
    ],
    'Pantry & Essentials': [
      'sugar',
      'salt',
      'oil',
      'spice',
      'masala',
      'sauce',
      'ketchup',
      'jam',
      'honey',
      'snack',
      'chip',
      'chocolate',
      'nut',
      'peanut',
      'vinegar',
      'சர்க்கரை',
      'உப்பு',
      'எண்ணெய்',
    ],
  };

  List<ShoppingGroup> organize(
    List<TodoTask> tasks, {
    bool includeCompleted = false,
  }) {
    final shoppingTasks = tasks.where((task) {
      if (!includeCompleted && task.completed) return false;
      if (task.category.toLowerCase() == 'shopping') return true;
      final lower = task.title.toLowerCase();
      return RegExp(r'\b(?:buy|grocer(?:y|ies)|shop|shopping)\b')
          .hasMatch(lower);
    }).toList();

    final seen = <String>{};
    final byAisle = <String, List<OrganizedShoppingItem>>{};

    for (final task in shoppingTasks) {
      final rawItems = _splitItems(task.title);
      for (final raw in rawItems) {
        final name = _cleanItemName(raw);
        if (name.isEmpty) continue;
        final dedupeKey = name.toLowerCase();
        if (!seen.add(dedupeKey)) continue;

        final aisle = classifyAisle(name);
        byAisle.putIfAbsent(aisle, () => []).add(
              OrganizedShoppingItem(
                taskId: task.id,
                name: name,
                aisle: aisle,
                priority: task.priority,
                completed: task.completed,
              ),
            );
      }
    }

    final groups = <ShoppingGroup>[];
    for (final aisle in _aisleOrder) {
      final items = byAisle[aisle];
      if (items == null || items.isEmpty) continue;
      items.sort((a, b) {
        if (a.completed != b.completed) return a.completed ? 1 : -1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      groups.add(ShoppingGroup(aisle: aisle, items: items));
    }
    return groups;
  }

  String classifyAisle(String item) {
    final lower = item.toLowerCase();
    for (final entry in _aisleKeywords.entries) {
      if (entry.value.any(lower.contains)) {
        return entry.key;
      }
    }
    return 'Other';
  }

  String summaryText(List<ShoppingGroup> groups, {bool isTamil = false}) {
    final itemCount = groups.fold<int>(0, (sum, g) => sum + g.items.length);
    if (itemCount == 0) {
      return isTamil
          ? 'உங்கள் ஷாப்பிங் பட்டியல் காலியாக உள்ளது.'
          : 'Your shopping list is empty.';
    }
    if (isTamil) {
      return '$itemCount ஷாப்பிங் பொருட்கள் ${groups.length} பிரிவுகளாக ஒழுங்குபடுத்தப்பட்டன.';
    }
    return 'Organized $itemCount ${itemCount == 1 ? 'item' : 'items'} across ${groups.length} ${groups.length == 1 ? 'aisle' : 'aisles'}.';
  }

  List<String> _splitItems(String title) {
    final stripped = title.replaceFirst(
      RegExp(
        r'^(?:buy|get|pick\s+up|shop\s+for|purchase|groceries\s*:|shopping\s*:|shopping\s+list\s*:)\s+',
        caseSensitive: false,
      ),
      '',
    );
    return stripped
        .split(RegExp(r'\s*(?:,|;|\band\b|&)\s*', caseSensitive: false))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
  }

  String _cleanItemName(String raw) {
    var cleaned = raw
        .replaceFirst(
          RegExp(r'^(?:some|a\s+few|a|an|the|buy|get)\s+', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'[.!?]+$'), '')
        .trim();
    if (cleaned.isEmpty) return '';
    return '${cleaned[0].toUpperCase()}${cleaned.substring(1)}';
  }
}
