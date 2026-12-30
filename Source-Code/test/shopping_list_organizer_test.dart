import 'package:flutter_test/flutter_test.dart';
import 'package:voice_todo/models/todo_task.dart';
import 'package:voice_todo/services/shopping_list_organizer.dart';

void main() {
  const organizer = ShoppingListOrganizer();

  test('splits, deduplicates, and groups shopping items by aisle', () {
    final tasks = [
      TodoTask(
        id: 's1',
        title: 'Buy milk, apples, bread, and soap',
        createdAt: DateTime(2026, 12, 29, 9),
        category: 'Shopping',
        priority: 'High',
      ),
      TodoTask(
        id: 's2',
        title: 'Buy Milk and tomatoes',
        createdAt: DateTime(2026, 12, 29, 10),
        category: 'Shopping',
      ),
      TodoTask(
        id: 's3',
        title: 'Buy old item',
        createdAt: DateTime(2026, 12, 28, 9),
        category: 'Shopping',
        completed: true,
      ),
      TodoTask(
        id: 'other',
        title: 'Finish assignment',
        createdAt: DateTime(2026, 12, 29, 9),
        category: 'College',
      ),
    ];

    final groups = organizer.organize(tasks);
    final byAisle = {
      for (final g in groups) g.aisle: g.items.map((i) => i.name).toList(),
    };

    expect(byAisle['Produce'], ['Apples', 'Tomatoes']);
    expect(byAisle['Dairy & Eggs'], ['Milk']); // deduplicated
    expect(byAisle['Bakery & Grains'], ['Bread']);
    expect(byAisle['Household & Personal Care'], ['Soap']);
    expect(groups.expand((g) => g.items), hasLength(5));

    expect(
      organizer.summaryText(groups),
      'Organized 5 items across 4 aisles.',
    );
  });

  test('handles empty shopping lists in English and Tamil', () {
    expect(organizer.organize(const []), isEmpty);
    expect(
      organizer.summaryText(const []),
      'Your shopping list is empty.',
    );
    expect(
      organizer.summaryText(const [], isTamil: true),
      contains('காலியாக உள்ளது'),
    );
  });
}
