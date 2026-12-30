import 'package:flutter_test/flutter_test.dart';
import 'package:voice_todo/services/action_plan_service.dart';

void main() {
  const service = ActionPlanService();

  test('turns a software idea into an actionable task with MVP steps', () {
    final plan = service.buildPlan('idea: launch a habit tracker app');
    final task = plan.toTask(
      id: 'plan-1',
      createdAt: DateTime(2026, 12, 29, 10),
    );

    expect(plan.idea, 'Launch a habit tracker app');
    expect(plan.category, 'Work');
    expect(plan.priority, 'High');
    expect(plan.steps, hasLength(5));
    expect(
      plan.steps.any((step) => step.toLowerCase().contains('prototype')),
      isTrue,
    );
    expect(task.subtasks, hasLength(5));
    expect(task.subtasks.first.id, 'plan-1-step-1');
    expect(task.subtasks.first.completed, isFalse);
  });

  test('turns a learning idea into a college study action plan', () {
    final plan = service.buildPlan('Learn Flutter state management');

    expect(plan.category, 'College');
    expect(plan.priority, 'Medium');
    expect(plan.steps, hasLength(5));
  });

  test('falls back cleanly for generic ideas and supports Tamil', () {
    final generic = service.buildPlan('Reorganize my garage workshop');
    expect(generic.steps, hasLength(5));
    expect(generic.goalSummary, contains('5-step action plan'));

    final tamil = service.buildPlan('புதிய செயலி உருவாக்கவும்', isTamil: true);
    expect(tamil.steps, isNotEmpty);
    expect(tamil.goalSummary, contains('செயல் திட்டம்'));
  });
}
