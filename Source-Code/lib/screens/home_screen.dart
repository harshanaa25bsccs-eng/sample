import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../models/todo_task.dart';
import '../services/action_plan_service.dart';
import '../services/daily_progress_service.dart';
import '../services/reminder_service.dart';
import '../services/shopping_list_organizer.dart';
import '../services/study_timetable_service.dart';
import '../services/task_breakdown_service.dart';
import '../services/task_repository.dart';
import '../services/task_scheduler.dart';
import '../services/voice_command_parser.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repository = TaskRepository();
  final _reminders = ReminderService();
  final _scheduler = TaskScheduler();
  final _dailyProgress = DailyProgressService();
  final _studyTimetableService = StudyTimetableService();
  final _shoppingOrganizer = const ShoppingListOrganizer();
  final _actionPlanService = const ActionPlanService();
  final _breakdown = const TaskBreakdownService();
  final _parser = VoiceCommandParser();
  final _speech = stt.SpeechToText();
  final _tts = FlutterTts();
  final _input = TextEditingController();

  List<TodoTask> _tasks = [];
  List<StudyBlock> _studyTimetable = const [];
  bool _ready = false;
  bool _listening = false;
  bool _speechAvailable = false;
  String _language = 'en';
  int _tab = 0;
  String? _taskFilter;
  String _search = '';
  bool _sortByPriority = true;

  bool get _isTamil => _language == 'ta';
  String _label(String english, String tamil) => _isTamil ? tamil : english;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeApp());
    unawaited(_initializeVoice());
  }

  @override
  void dispose() {
    _input.dispose();
    unawaited(_speech.stop());
    unawaited(_tts.stop());
    super.dispose();
  }

  Future<void> _loadTasks() async {
    try {
      final tasks = await _repository.load();
      if (mounted) setState(() {
        _tasks = tasks;
        _ready = true;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _ready = true);
        _showMessage('Could not load saved tasks: $error');
      }
    }
  }

  Future<void> _initializeVoice() async {
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (mounted) setState(() => _listening = status == 'listening');
        },
        onError: (error) {
          if (mounted) _showMessage('Speech recognition: ${error.errorMsg}');
        },
      );
      if (mounted) setState(() => _speechAvailable = available);
      await _tts.setLanguage(_isTamil ? 'ta-IN' : 'en-US');
      await _tts.awaitSpeakCompletion(true);
    } catch (error) {
      if (mounted) _showMessage('Could not initialize voice services: $error');
    }
  }

  Future<void> _initializeReminders() async {
    try {
      final permissionGranted = await _reminders.initialize();
      if (permissionGranted == false && mounted) {
        _showMessage('Notification permission was denied. Android reminders are disabled.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not initialize task reminders: $error');
    }
  }

  Future<void> _initializeApp() async {
    await _initializeReminders();
    await _loadTasks();
    for (final task in _tasks) {
      try {
        await _reminders.schedule(task);
      } catch (error) {
        if (mounted) _showMessage('Could not schedule “${task.title}”: $error');
      }
    }
  }

  Future<bool> _saveTasks() async {
    try {
      await _repository.save(_tasks);
      return true;
    } catch (error) {
      _showMessage('Could not save your task changes: $error');
      return false;
    }
  }

  Future<void> _startListening() async {
    if (!_speechAvailable) {
      _showMessage('Speech recognition is unavailable. Check microphone access.');
      return;
    }
    if (_listening) {
      await _speech.stop();
      return;
    }
    try {
      await _speech.listen(
        localeId: _isTamil ? 'ta_IN' : 'en_US',
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 4),
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() => _input.text = result.recognizedWords);
          if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
            unawaited(_runCommand(result.recognizedWords));
          }
        },
      );
    } catch (error) {
      _showMessage('Could not start speech recognition: $error');
    }
  }

  Future<void> _runCommand(String text, {bool manual = false}) async {
    final command = _parser.parse(text);
    switch (command.type) {
      case CommandType.add:
        final task = TodoTask(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: command.title!,
          createdAt: DateTime.now(),
          dueAt: command.dueAt,
          category: command.category ?? 'Other',
          priority: command.priority ?? 'Medium',
          repeatWeekday: command.repeatWeekday,
          repeatIntervalHours: command.repeatIntervalHours,
        );
        setState(() {
          _tasks = [..._tasks, task];
          _input.clear();
          _tab = 1;
          _taskFilter = null;
        });
        if (!await _saveTasks()) break;
        try {
          await _reminders.schedule(task);
        } catch (error) {
          _showMessage('Task saved, but its reminder could not be scheduled: $error');
        }
        await _respond(
          _isTamil ? 'பணி சேர்க்கப்பட்டது.' : 'Your task has been added.',
        );
        break;
      case CommandType.delete:
        await _confirmDelete(command.target);
        break;
      case CommandType.complete:
        await _completeTask(command.target);
        break;
      case CommandType.clearCompleted:
        await _clearCompletedTasks();
        break;
      case CommandType.edit:
        await _editTask(
          command.target,
          dueAt: command.dueAt,
          priority: command.priority,
        );
        break;
      case CommandType.list:
        if (command.filter == 'week') {
          setState(() => _tab = 2);
          await _respond(_weeklySummary());
        } else if (command.filter == 'daily_summary') {
          setState(() => _tab = 0);
          await _respond(_dailySummary());
        } else if (command.filter == 'remaining_count') {
          final remaining = _tasks.where((task) => !task.completed).length;
          await _respond(
            _isTamil
                ? '$remaining பணிகள் மீதமுள்ளன.'
                : 'You have $remaining ${remaining == 1 ? 'task' : 'tasks'} remaining.',
          );
        } else if (command.filter == 'next_upcoming') {
          final pending = _tasks.where((task) => !task.completed).toList()
            ..sort((a, b) {
              if (a.dueAt != null && b.dueAt != null) {
                return a.dueAt!.compareTo(b.dueAt!);
              }
              if (a.dueAt != null) return -1;
              if (b.dueAt != null) return 1;
              return a.priorityRank.compareTo(b.priorityRank);
            });
          setState(() {
            _tab = 1;
            _taskFilter = 'pending';
            _search = '';
          });
          if (pending.isEmpty) {
            await _respond(
              _isTamil
                  ? 'வரவிருக்கும் பணிகள் இல்லை.'
                  : 'You have no upcoming tasks.',
            );
          } else {
            final next = pending.first;
            final when = next.dueAt != null
                ? ' at ${DateFormat('MMM d, h:mm a').format(next.dueAt!)}'
                : '';
            await _respond('Your next upcoming task is ${next.title}$when.');
          }
        } else if (command.filter == 'read_reminders') {
          final pending = _tasks.where((task) => !task.completed).toList()
            ..sort((a, b) => (a.dueAt ?? a.createdAt).compareTo(b.dueAt ?? b.createdAt));
          if (pending.isEmpty) {
            await _respond(
              _isTamil
                  ? 'படிக்க நினைவூட்டல்கள் இல்லை.'
                  : 'You have no active reminders.',
            );
          } else {
            final spoken = pending.map((task) {
              final when = task.dueAt != null
                  ? ' (${DateFormat('MMM d, h:mm a').format(task.dueAt!)})'
                  : '';
              return '${task.title}$when';
            }).join('. ');
            await _respond('Your reminders: $spoken.');
          }
        } else if (command.filter == 'by_priority' ||
            command.filter == 'priority_high' ||
            command.filter == 'priority_medium' ||
            command.filter == 'priority_low') {
          setState(() {
            _tab = 1;
            _taskFilter = command.filter;
            _sortByPriority = true;
            _search = '';
          });
          final tasks = _visibleTasks;
          final response = tasks.isEmpty
              ? (_isTamil
                  ? 'இந்த முக்கியத்துவ நிலையில் பணிகள் இல்லை.'
                  : 'There are no matching tasks.')
              : '${_isTamil ? 'முக்கியத்துவ வரிசையில் பணிகள்:' : 'Tasks prioritized by importance:'} ${tasks.map((task) => '${task.title} (${task.priority})').join('. ')}';
          await _respond(response);
        } else {
          setState(() {
            _tab = 1;
            _taskFilter = command.filter ?? 'today';
            _search = '';
          });
          final tasks = _visibleTasks;
          final response = tasks.isEmpty
              ? (_isTamil ? 'இந்த நாளுக்கு பணிகள் இல்லை.' : 'There are no tasks for this day.')
              : '${_isTamil ? 'உங்கள் பணிகள்:' : 'Your tasks:'} ${tasks.map((task) => task.title).join('. ')}';
          await _respond(response);
        }
        break;
      case CommandType.search:
        if ((command.query ?? '').isEmpty) {
          _showMessage('Say what task you want to search for.');
          break;
        }
        setState(() {
          _tab = 1;
          _taskFilter = null;
          _search = command.query!;
        });
        await _respond('Searching for ${command.query}.');
        break;
      case CommandType.schedule:
        await _scheduleTasksForToday();
        break;
      case CommandType.remindPending:
        await _createRemindersForPending();
        break;
      case CommandType.breakdown:
        await _breakDownTaskByTarget(command.target);
        break;
      case CommandType.planWeek:
        await _planEntireWeek();
        break;
      case CommandType.studyTimetable:
        await _createStudyTimetable(subjectsText: command.query);
        break;
      case CommandType.organizeShopping:
        await _organizeShoppingList();
        break;
      case CommandType.actionPlan:
        await _createActionPlan(ideaText: command.query);
        break;
      case CommandType.unknown:
        if (manual && text.trim().isNotEmpty) {
          final task = TodoTask(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: text.trim(),
            createdAt: DateTime.now(),
          );
          setState(() {
            _tasks = [..._tasks, task];
            _input.clear();
            _tab = 1;
          });
          if (!await _saveTasks()) break;
          await _respond('Your task has been added.');
        } else {
          _showMessage(
            'Try “Add a task to finish my assignment” or “What are my tasks today?”',
          );
        }
        break;
    }
  }

  Future<void> _clearCompletedTasks() async {
    final completedTasks = _tasks.where((task) => task.completed).toList();
    if (completedTasks.isEmpty) {
      await _respond(
        _isTamil
            ? 'அழிக்க முடிந்த பணிகள் இல்லை.'
            : 'There are no completed tasks to clear.',
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_label('Clear completed tasks?', 'முடிந்த பணிகளை அழிக்கவா?')),
        content: Text(
          '${completedTasks.length} completed ${completedTasks.length == 1 ? 'task' : 'tasks'} will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_label('Keep tasks', 'வைத்திரு')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_label('Clear all', 'அனைத்தையும் அழி')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _tasks = _tasks.where((task) => !task.completed).toList());
    if (!await _saveTasks()) return;
    for (final task in completedTasks) {
      try {
        await _reminders.cancel(task);
      } catch (_) {}
    }
    await _respond(
      _isTamil
          ? '${completedTasks.length} முடிந்த பணிகள் அழிக்கப்பட்டன.'
          : 'Cleared ${completedTasks.length} completed ${completedTasks.length == 1 ? 'task' : 'tasks'}.',
    );
  }

  Future<void> _confirmDelete(String? target) async {
    final task = _findTask(target);
    if (task == null) {
      _showMessage('I could not find a matching task.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this task?'),
        content: Text('“${task.title}” will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep task'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _tasks = _tasks.where((item) => item.id != task.id).toList());
    if (!await _saveTasks()) return;
    try {
      await _reminders.cancel(task);
    } catch (error) {
      _showMessage('Task deleted, but its notification could not be cleared: $error');
    }
    await _respond('Task deleted.');
  }

  Future<void> _completeTask(String? target) async {
    final task = _findTask(target);
    if (task == null) {
      _showMessage('I could not find a matching task.');
      return;
    }
    await _setTaskCompleted(task, completed: true);
  }

  Future<void> _setTaskCompleted(
    TodoTask task, {
    required bool completed,
  }) async {
    if (task.completed == completed) return;
    TodoTask? recurringTask;
    setState(() {
      _tasks = _tasks
          .map((item) => item.id == task.id
              ? item.copyWith(completed: completed)
              : item)
          .toList();
      if (completed && task.repeatWeekday != null && task.dueAt != null) {
        var days = (task.repeatWeekday! - task.dueAt!.weekday) % 7;
        if (days == 0) days = 7;
        final nextDue = task.dueAt!.add(Duration(days: days));
        recurringTask = TodoTask(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: task.title,
            createdAt: DateTime.now(),
            dueAt: nextDue,
            category: task.category,
            priority: task.priority,
            repeatWeekday: task.repeatWeekday,
          );
        _tasks.add(recurringTask!);
      } else if (completed && task.repeatIntervalHours != null) {
        final base = task.dueAt ?? DateTime.now();
        final nextDue = base.add(Duration(hours: task.repeatIntervalHours!));
        recurringTask = TodoTask(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: task.title,
          createdAt: DateTime.now(),
          dueAt: nextDue,
          category: task.category,
          priority: task.priority,
          repeatIntervalHours: task.repeatIntervalHours,
        );
        _tasks.add(recurringTask!);
      }
    });
    if (!await _saveTasks()) return;
    try {
      await _reminders.cancel(task);
    } catch (error) {
      _showMessage('Task updated, but its notification could not be cleared: $error');
    }
    if (recurringTask != null) {
      try {
        await _reminders.schedule(recurringTask!);
      } catch (error) {
        _showMessage('Next recurring reminder could not be scheduled: $error');
      }
    }
    await _respond(task.completed ? 'Task marked as pending.' : 'Task completed.');
  }

  Future<void> _scheduleTasksForToday() async {
    final result = _scheduler.scheduleForToday(_tasks);
    if (result.scheduledTasks.isEmpty) {
      setState(() {
        _tab = 1;
        _taskFilter = 'today';
        _sortByPriority = false;
        _search = '';
      });
      await _respond(
        _isTamil
            ? 'நிலுவையில் உள்ள அனைத்து பணிகளுக்கும் ஏற்கனவே நேரம் ஒதுக்கப்பட்டுள்ளது.'
            : 'All pending tasks are already scheduled.',
      );
      return;
    }

    setState(() {
      _tasks = result.updatedTasks;
      _tab = 1;
      _taskFilter = 'today';
      _sortByPriority = false;
      _search = '';
    });
    if (!await _saveTasks()) return;
    for (final task in result.scheduledTasks) {
      try {
        await _reminders.schedule(task);
      } catch (error) {
        _showMessage('Could not schedule “${task.title}”: $error');
      }
    }
    final first = result.scheduledTasks.first;
    final firstTime = DateFormat('h:mm a').format(first.dueAt!);
    final count = result.scheduledTasks.length;
    await _respond(
      _isTamil
          ? '$count பணிகள் இன்று திட்டமிடப்பட்டன. முதல் பணி: ${first.title}, $firstTime.'
          : 'Scheduled $count ${count == 1 ? 'task' : 'tasks'} for today, starting with ${first.title} at $firstTime.',
    );
  }

  Future<void> _createActionPlan({String? ideaText}) async {
    var rawIdea = ideaText?.trim() ?? '';
    if (rawIdea.isEmpty) {
      var draft = '';
      final entered = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            _label('Turn idea into action plan', 'யோசனையை செயல் திட்டமாக மாற்று'),
          ),
          content: TextField(
            autofocus: true,
            onChanged: (text) => draft = text,
            decoration: InputDecoration(
              hintText: _label(
                'e.g. Launch a student study blog',
                'எ.கா. புதிய படிப்பு வலைப்பதிவு தொடங்க',
              ),
            ),
            onSubmitted: (text) => Navigator.pop(context, text.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_label('Cancel', 'ரத்து')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, draft.trim()),
              child: Text(_label('Create plan', 'திட்டம் உருவாக்கு')),
            ),
          ],
        ),
      );
      if (entered == null || entered.isEmpty) return;
      rawIdea = entered;
    }

    final plan = _actionPlanService.buildPlan(rawIdea, isTamil: _isTamil);
    final task = plan.toTask(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      createdAt: DateTime.now(),
    );
    setState(() {
      _tasks = [..._tasks, task];
      _input.clear();
      _tab = 1;
      _taskFilter = null;
      _search = '';
    });
    if (!await _saveTasks()) return;
    await _respond(plan.goalSummary);
  }

  Future<void> _organizeShoppingList() async {
    final groups = _shoppingOrganizer.organize(_tasks);
    setState(() {
      _tab = 1;
      _taskFilter = 'shopping';
      _search = '';
    });
    await _respond(
      _shoppingOrganizer.summaryText(groups, isTamil: _isTamil),
    );
  }

  Future<void> _createStudyTimetable({String? subjectsText}) async {
    final extraSubjects = _parseSubjects(subjectsText);
    final blocks = _studyTimetableService.buildTimetable(
      _tasks,
      extraSubjects: extraSubjects,
      isTamil: _isTamil,
    );
    setState(() {
      _studyTimetable = blocks;
      _tab = 2;
    });
    final first = blocks.first;
    final firstTime = DateFormat('h:mm a').format(first.start);
    await _respond(
      _isTamil
          ? '${blocks.length} படிப்பு நேரப் பிரிவுகளுடன் அட்டவணை உருவாக்கப்பட்டது. முதல் பாடம்: ${first.subject} ($firstTime).'
          : 'Created a study timetable with ${blocks.length} sessions, starting with ${first.subject} at $firstTime.',
    );
  }

  Future<void> _applyStudyTimetableToTasks() async {
    if (_studyTimetable.isEmpty) return;
    final newTasks = _studyTimetableService.toTodoTasks(_studyTimetable);
    setState(() {
      _tasks = [..._tasks, ...newTasks];
    });
    if (!await _saveTasks()) return;
    final batch = await _reminders.schedulePending(newTasks);
    final note = batch.platformSupported
        ? ''
        : ' (OS notifications run on Android)';
    await _respond(
      _isTamil
          ? '${newTasks.length} படிப்பு அமர்வுகள் பணிகளில் சேர்க்கப்பட்டன.'
          : 'Added ${newTasks.length} study sessions to your tasks and reminders$note.',
    );
  }

  List<String> _parseSubjects(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    return raw
        .split(RegExp(r'\s*(?:,|;|/|\band\b|&)\s*', caseSensitive: false))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
  }

  Future<void> _planEntireWeek() async {
    final plan = _scheduler.planWeek(_tasks);
    if (plan.scheduledTasks.isEmpty) {
      setState(() => _tab = 2);
      await _respond(
        _isTamil
            ? 'நிலுவையில் உள்ள அனைத்து பணிகளும் ஏற்கனவே திட்டமிடப்பட்டுள்ளன.'
            : 'All pending tasks are already planned ahead.',
      );
      return;
    }

    setState(() {
      _tasks = plan.updatedTasks;
      _tab = 2;
    });
    if (!await _saveTasks()) return;

    final batch = await _reminders.schedulePending(plan.scheduledTasks);
    final count = plan.scheduledTasks.length;
    final reminderNote = batch.platformSupported
        ? ''
        : ' (OS notifications run on Android)';
    await _respond(
      _isTamil
          ? 'இந்த வாரத்திற்கு $count பணிகள் சமமாக திட்டமிடப்பட்டன.'
          : 'Planned $count ${count == 1 ? 'task' : 'tasks'} across your week$reminderNote.',
    );
  }

  Future<void> _createRemindersForPending() async {
    final pendingCount = _tasks.where((task) => !task.completed).length;
    if (pendingCount == 0) {
      await _respond(
        _isTamil
            ? 'நிலுவையில் பணிகள் இல்லை.'
            : 'There are no pending tasks to remind you about.',
      );
      return;
    }

    final plan = _scheduler.schedulePendingReminders(_tasks);
    final updatedTasks = plan.updatedTasks;
    final assignedCount = plan.scheduledTasks.length;

    setState(() {
      _tasks = updatedTasks;
      _tab = 1;
      _taskFilter = 'pending';
      _search = '';
    });

    if (assignedCount > 0 && !await _saveTasks()) return;

    final batch = await _reminders.schedulePending(updatedTasks);
    if (!batch.platformSupported) {
      await _respond(
        _isTamil
            ? '${batch.eligibleCount} நிலுவை பணிகளுக்கு நினைவூட்டல் நேரம் அமைக்கப்பட்டது. Android-இல் அறிவிப்புகள் இயங்கும்.'
            : assignedCount > 0
                ? 'Assigned reminder times for $assignedCount pending ${assignedCount == 1 ? 'task' : 'tasks'} (${batch.eligibleCount} total with future reminders; OS notifications run on Android).'
                : '${batch.eligibleCount} pending ${batch.eligibleCount == 1 ? 'task already has' : 'tasks already have'} future reminder times (OS notifications run on Android).',
      );
      return;
    }

    final failureSuffix = batch.failedCount > 0
        ? ' (${batch.failedCount} could not be scheduled)'
        : '';
    await _respond(
      _isTamil
          ? '${batch.scheduledCount} நிலுவை பணிகளுக்கு நினைவூட்டல்கள் அமைக்கப்பட்டன.'
          : 'Created reminders for ${batch.scheduledCount} pending ${batch.scheduledCount == 1 ? 'task' : 'tasks'}$failureSuffix.',
    );
  }

  Future<void> _breakDownTaskByTarget(String? target) async {
    TodoTask? task;
    if (target != null && target.isNotEmpty) {
      task = _findTask(target);
      if (task == null) {
        _showMessage('I could not find a matching task to break down.');
        return;
      }
    } else {
      final candidates = _tasks
          .where((item) => !item.completed && !item.hasSubtasks)
          .toList()
        ..sort((a, b) => a.priorityRank.compareTo(b.priorityRank));
      if (candidates.isEmpty) {
        final pending = _tasks.where((item) => !item.completed).toList();
        if (pending.isEmpty) {
          await _respond(
            _isTamil
                ? 'பிரிக்க நிலுவைப் பணிகள் இல்லை.'
                : 'There are no pending tasks to break down.',
          );
          return;
        }
        await _respond(
          _isTamil
              ? 'அனைத்து நிலுவைப் பணிகளுக்கும் ஏற்கனவே படிகள் உள்ளன.'
              : 'All pending tasks already have smaller steps.',
        );
        return;
      }
      task = candidates.first;
    }
    await _breakDownTask(task);
  }

  Future<void> _breakDownTask(TodoTask task) async {
    final steps = _breakdown.breakDown(task, isTamil: _isTamil);
    final updated = task.copyWith(subtasks: steps);
    setState(() {
      _tasks = _tasks.map((item) => item.id == task.id ? updated : item).toList();
      _tab = 1;
    });
    if (!await _saveTasks()) return;
    await _respond(
      _isTamil
          ? '${task.title} பணி ${steps.length} சிறிய படிகளாக பிரிக்கப்பட்டது.'
          : 'Broke "${task.title}" into ${steps.length} smaller steps.',
    );
  }

  Future<void> _toggleSubtask(
    TodoTask task,
    TodoSubtask step, {
    required bool completed,
  }) async {
    final updatedSteps = task.subtasks
        .map((item) =>
            item.id == step.id ? item.copyWith(completed: completed) : item)
        .toList();
    final updatedTask = task.copyWith(subtasks: updatedSteps);
    setState(() {
      _tasks = _tasks
          .map((item) => item.id == task.id ? updatedTask : item)
          .toList();
    });
    if (!await _saveTasks()) return;
    if (completed && updatedSteps.every((item) => item.completed)) {
      _showMessage(
        _isTamil
            ? 'அனைத்து படிகளும் முடிந்தன! பணியை முடிக்கலாம்.'
            : 'All steps completed! Check off "${task.title}" when ready.',
      );
    }
  }

  Future<void> _promptAddSubtask(TodoTask task) async {
    var draft = '';
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_label('Add a smaller step', 'சிறிய படி சேர்க்கவும்')),
        content: TextField(
          autofocus: true,
          onChanged: (text) => draft = text,
          decoration: InputDecoration(
            hintText: _label('e.g. Draft the outline', 'எ.கா. திட்டம் எழுதவும்'),
          ),
          onSubmitted: (text) => Navigator.pop(context, text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_label('Cancel', 'ரத்து')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft.trim()),
            child: Text(_label('Add step', 'சேர்')),
          ),
        ],
      ),
    );
    if (value == null || value.isEmpty) return;

    final step = TodoSubtask(
      id: '${task.id}-step-${DateTime.now().microsecondsSinceEpoch}',
      title: value,
    );
    final updatedTask = task.copyWith(subtasks: [...task.subtasks, step]);
    setState(() {
      _tasks = _tasks
          .map((item) => item.id == task.id ? updatedTask : item)
          .toList();
    });
    await _saveTasks();
  }

  Future<void> _editTask(
    String? target, {
    DateTime? dueAt,
    String? priority,
  }) async {
    final task = _findTask(target);
    if (task == null || (dueAt == null && priority == null)) {
      _showMessage('I could not find that task or recognize the requested change.');
      return;
    }
    final updated = task.copyWith(dueAt: dueAt, priority: priority);
    setState(() {
      _tasks = _tasks.map((item) => item.id == task.id ? updated : item).toList();
    });
    if (!await _saveTasks()) return;
    if (dueAt != null) {
      try {
        await _reminders.cancel(task);
        await _reminders.schedule(updated);
      } catch (error) {
        _showMessage('Task updated, but its reminder could not be rescheduled: $error');
      }
    }
    if (priority != null && dueAt == null) {
      await _respond(
        _isTamil
            ? '${task.title} முக்கியத்துவம் $priority என மாற்றப்பட்டது.'
            : 'Set ${task.title} to $priority priority.',
      );
    } else if (dueAt != null && priority == null) {
      await _respond('Updated ${task.title} to ${DateFormat.MMMd().format(dueAt)}.');
    } else {
      await _respond(
        'Updated ${task.title} to ${DateFormat.MMMd().format(dueAt!)} ($priority priority).',
      );
    }
  }

  Future<void> _setTaskPriority(TodoTask task, String priority) async {
    if (task.priority == priority) return;
    final updated = task.copyWith(priority: priority);
    setState(() {
      _tasks = _tasks.map((item) => item.id == task.id ? updated : item).toList();
    });
    if (!await _saveTasks()) return;
    await _respond(
      _isTamil
          ? '${task.title} முக்கியத்துவம் $priority என மாற்றப்பட்டது.'
          : 'Set ${task.title} to $priority priority.',
    );
  }

  TodoTask? _findTask(String? phrase) {
    if (phrase == null || phrase.trim().isEmpty) return null;
    final query = phrase.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), '').trim();
    if (query.isEmpty) return null;
    for (final task in _tasks) {
      final title = task.title.toLowerCase();
      if (title.contains(query) || query.contains(title)) return task;
    }
    return null;
  }

  Future<void> _respond(String response) async {
    _showMessage(response);
    try {
      await _tts.setLanguage(_isTamil ? 'ta-IN' : 'en-US');
      await _tts.speak(response);
    } catch (error) {
      _showMessage('Task updated, but spoken feedback is unavailable: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<TodoTask> get _visibleTasks {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _tasks.where((task) {
      if (_search.isNotEmpty) {
        return task.title.toLowerCase().contains(_search.toLowerCase());
      }
      switch (_taskFilter) {
        case 'pending':
        case 'by_priority':
          return !task.completed;
        case 'shopping':
          return !task.completed &&
              (task.category.toLowerCase() == 'shopping' ||
                  RegExp(r'\b(?:buy|grocer(?:y|ies)|shop|shopping)\b')
                      .hasMatch(task.title.toLowerCase()));
        case 'priority_high':
          return !task.completed && task.priority.toLowerCase() == 'high';
        case 'priority_medium':
          return !task.completed && task.priority.toLowerCase() == 'medium';
        case 'priority_low':
          return !task.completed && task.priority.toLowerCase() == 'low';
        case 'completed':
          return task.completed;
        case 'today':
          return !task.completed &&
              task.dueAt != null &&
              task.dueAt!.year == today.year &&
              task.dueAt!.month == today.month &&
              task.dueAt!.day == today.day;
        case 'tomorrow':
          final tomorrow = today.add(const Duration(days: 1));
          return !task.completed &&
              task.dueAt != null &&
              task.dueAt!.year == tomorrow.year &&
              task.dueAt!.month == tomorrow.month &&
              task.dueAt!.day == tomorrow.day;
        default:
          return true;
      }
    }).toList()
      ..sort(_compareTasks);
  }

  int _compareTasks(TodoTask a, TodoTask b) {
    if (a.completed != b.completed) return a.completed ? 1 : -1;
    if (_sortByPriority) {
      final priorityCompare = a.priorityRank.compareTo(b.priorityRank);
      if (priorityCompare != 0) return priorityCompare;
    }
    if (a.dueAt != null && b.dueAt != null) {
      final dueCompare = a.dueAt!.compareTo(b.dueAt!);
      if (dueCompare != 0) return dueCompare;
    } else if (a.dueAt != null) {
      return -1;
    } else if (b.dueAt != null) {
      return 1;
    }
    if (!_sortByPriority) {
      final priorityCompare = a.priorityRank.compareTo(b.priorityRank);
      if (priorityCompare != 0) return priorityCompare;
    }
    return a.createdAt.compareTo(b.createdAt);
  }

  String _dailySummary() =>
      _dailyProgress.summaryText(_tasks, isTamil: _isTamil);

  String _weeklySummary() {
    final now = DateTime.now();
    final startOfWeek = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - DateTime.monday));
    final scheduled = _tasks.where((task) =>
        task.dueAt != null &&
        !task.dueAt!.isBefore(startOfWeek) &&
        task.dueAt!.isBefore(startOfWeek.add(const Duration(days: 7))));
    final completed = scheduled.where((task) => task.completed).length;
    if (_isTamil) {
      return 'இந்த வாரம்: ${scheduled.length} பணிகளில் $completed முடிக்கப்பட்டன.';
    }
    return 'This week: $completed of ${scheduled.length} scheduled tasks completed.';
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _dashboard(),
      _taskPage(),
      _progressPage(),
      _settingsPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F8FC),
        title: const Row(
          children: [
            Icon(Icons.graphic_eq_rounded, color: Color(0xFF2563EB)),
            SizedBox(width: 8),
            Text('VoiceTodo', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: PopupMenuButton<String>(
              tooltip: 'Choose language',
              onSelected: (value) => setState(() => _language = value),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'en', child: Text('English')),
                PopupMenuItem(value: 'ta', child: Text('தமிழ்')),
              ],
              child: Chip(
                avatar: const Icon(Icons.language, size: 18),
                label: Text(_isTamil ? 'தமிழ்' : 'EN'),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: _ready
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Column(
                      children: [
                        Expanded(child: pages[_tab]),
                        const SizedBox(height: 12),
                        _commandBar(),
                      ],
                    ),
                  )
                : const Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() {
          _tab = index;
          if (index == 1) {
            _taskFilter = null;
            _search = '';
          }
        }),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.grid_view_rounded),
            label: _label('Home', 'முகப்பு'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.checklist_rounded),
            label: _label('Tasks', 'பணிகள்'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.insights_rounded),
            label: _label('Progress', 'முன்னேற்றம்'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.tune_rounded),
            label: _label('Settings', 'அமைப்புகள்'),
          ),
        ],
      ),
    );
  }

  Widget _dashboard() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayTasks = _tasks.where((task) =>
        !task.completed &&
        task.dueAt != null &&
        task.dueAt!.year == today.year &&
        task.dueAt!.month == today.month &&
        task.dueAt!.day == today.day);
    final pending = _tasks.where((task) => !task.completed).length;
    final completed = _tasks.where((task) => task.completed).length;
    final upcoming = _tasks.where((task) =>
        !task.completed && task.dueAt != null && task.dueAt!.isAfter(now)).length;
    final recent = _tasks.where((task) => !task.completed).toList()
      ..sort((a, b) {
        final priorityCompare = a.priorityRank.compareTo(b.priorityRank);
        if (priorityCompare != 0) return priorityCompare;
        return (a.dueAt ?? a.createdAt).compareTo(b.dueAt ?? b.createdAt);
      });

    return ListView(
      children: [
        Text(
          _label('Good day 👋', 'வணக்கம் 👋'),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF14213D),
              ),
        ),
        const SizedBox(height: 4),
        Text(
          DateFormat('EEEE, MMMM d').format(now),
          style: const TextStyle(color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 18),
        _voiceCard(),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: _createRemindersForPending,
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                label: Text(_label('Remind pending', 'நிலுவை நினைவூட்டல்')),
              ),
              FilledButton.tonalIcon(
                onPressed: _scheduleTasksForToday,
                icon: const Icon(Icons.event_available_rounded),
                label: Text(_label('Schedule today', 'இன்று திட்டமிடு')),
              ),
              FilledButton.tonalIcon(
                onPressed: _planEntireWeek,
                icon: const Icon(Icons.date_range_rounded),
                label: Text(_label('Plan week', 'வார திட்டம்')),
              ),
              OutlinedButton.icon(
                onPressed: _createStudyTimetable,
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: Text(_label('Study timetable', 'படிப்பு அட்டவணை')),
              ),
              OutlinedButton.icon(
                onPressed: _createActionPlan,
                icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                label: Text(_label('Action plan', 'செயல் திட்டம்')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _dailyProgressCard(),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 700 ? 4 : 2;
            const spacing = 12.0;
            final width = (constraints.maxWidth - (columns - 1) * spacing) / columns;
            final cards = [
              _statCard('Today', todayTasks.length.toString(), Icons.today, const Color(0xFF2563EB)),
              _statCard('Pending', pending.toString(), Icons.pending_actions, const Color(0xFFF59E0B)),
              _statCard('Completed', completed.toString(), Icons.task_alt, const Color(0xFF10B981)),
              _statCard('Upcoming', upcoming.toString(), Icons.notifications_active_outlined, const Color(0xFF8B5CF6)),
            ];
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: cards.map((card) => SizedBox(width: width, child: card)).toList(),
            );
          },
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                _label("What's next", 'அடுத்த பணிகள்'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _tab = 1),
              child: Text(_label('All tasks', 'அனைத்தும்')),
            ),
          ],
        ),
        if (recent.isEmpty)
          _emptyCard()
        else
          ...recent.take(3).map(_taskTile),
      ],
    );
  }

  Widget _voiceCard() => Card(
        clipBehavior: Clip.antiAlias,
        color: const Color(0xFF1D4ED8),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _label('Talk. We’ll take it from here.', 'சொல்லுங்கள். நாங்கள் பார்த்துக்கொள்கிறோம்.'),
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _label('“Add a task to finish my assignment tomorrow”', '“நாளை பணியை முடிக்க நினைவூட்டு”'),
                      style: const TextStyle(color: Color(0xFFDCE8FF), fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                onPressed: _startListening,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _listening ? Colors.red : const Color(0xFF1D4ED8),
                  minimumSize: const Size(58, 58),
                ),
                icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded, size: 28),
                tooltip: _listening ? 'Stop listening' : 'Speak a task',
              ),
            ],
          ),
        ),
      );

  Widget _dailyProgressCard() {
    final snap = _dailyProgress.todaySnapshot(_tasks);
    final streak = _dailyProgress.completionStreak(_tasks);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _tab = 2),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.trending_up_rounded, color: Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _label('Daily progress', 'இன்றைய முன்னேற்றம்'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF14213D),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withAlpha(24),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${snap.percentComplete}%',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: snap.completionRate,
                  backgroundColor: const Color(0xFFE7EEF9),
                  color: snap.percentComplete == 100 && snap.scheduledToday > 0
                      ? const Color(0xFF10B981)
                      : const Color(0xFF2563EB),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    snap.scheduledToday == 0
                        ? _label('No tasks scheduled today', 'இன்று பணிகள் இல்லை')
                        : _label(
                            '${snap.completedToday}/${snap.scheduledToday} done today',
                            '${snap.completedToday}/${snap.scheduledToday} முடிந்தன',
                          ),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                  ),
                  if (snap.totalSubtasksToday > 0)
                    Text(
                      _label(
                        '${snap.completedSubtasksToday}/${snap.totalSubtasksToday} steps',
                        '${snap.completedSubtasksToday}/${snap.totalSubtasksToday} படிகள்',
                      ),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                    ),
                  if (snap.overdueCount > 0)
                    Text(
                      _label('${snap.overdueCount} overdue', '${snap.overdueCount} தாமதம்'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  if (streak > 0)
                    Text(
                      _label('$streak-day streak', '$streak நாள் தொடர்'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dailyTrendCard() {
    final history = _dailyProgress.last7Days(_tasks);
    final streak = _dailyProgress.completionStreak(_tasks);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart_rounded, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _label('Daily progress (last 7 days)', 'தினசரி முன்னேற்றம் (7 நாட்கள்)'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
                if (streak > 0)
                  Text(
                    _label('$streak-day streak', '$streak நாள் தொடர்'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F766E),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 108,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final snap in history)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              snap.scheduledToday == 0 ? '–' : '${snap.percentComplete}%',
                              style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 52 *
                                  (snap.scheduledToday == 0
                                      ? 0.08
                                      : snap.completionRate.clamp(0.12, 1.0)),
                              decoration: BoxDecoration(
                                color: snap.scheduledToday == 0
                                    ? const Color(0xFFE2E8F0)
                                    : snap.percentComplete == 100
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFF2563EB),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat.E().format(snap.date).substring(0, 1),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 15),
              Text(value, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
              Text(title, style: const TextStyle(color: Color(0xFF64748B))),
            ],
          ),
        ),
      );

  Widget _taskPage() {
    final tasks = _visibleTasks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _search.isNotEmpty
                    ? _label('Search results', 'தேடல் முடிவுகள்')
                    : _taskFilter == 'today'
                        ? _label("Today's tasks", 'இன்றைய பணிகள்')
                        : _taskFilter == 'tomorrow'
                            ? _label("Tomorrow's schedule", 'நாளைய அட்டவணை')
                            : _taskFilter == 'pending'
                                ? _label('Pending tasks', 'நிலுவையில் உள்ள பணிகள்')
                                : _taskFilter == 'by_priority'
                                    ? _label('Prioritized by importance', 'முக்கியத்துவ வரிசை')
                                    : _taskFilter == 'priority_high'
                                        ? _label('High priority tasks', 'அதிக முக்கியத்துவப் பணிகள்')
                                        : _taskFilter == 'priority_medium'
                                            ? _label('Medium priority tasks', 'நடுத்தர முக்கியத்துவப் பணிகள்')
                                            : _taskFilter == 'priority_low'
                                                ? _label('Low priority tasks', 'குறைந்த முக்கியத்துவப் பணிகள்')
                                                : _taskFilter == 'completed'
                                                    ? _label('Completed tasks', 'நிறைவு செய்த பணிகள்')
                                                    : _taskFilter == 'shopping'
                                                        ? _label('Shopping list', 'ஷாப்பிங் பட்டியல்')
                                                        : _label('All tasks', 'அனைத்து பணிகள்'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: _scheduleTasksForToday,
              icon: const Icon(Icons.schedule_rounded, size: 18),
              label: Text(_label('Schedule today', 'இன்று திட்டமிடு')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (value) => setState(() {
            _search = value;
            _taskFilter = null;
          }),
          decoration: const InputDecoration(
            hintText: 'Search tasks',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                selected: _sortByPriority,
                avatar: const Icon(Icons.priority_high_rounded, size: 16),
                label: Text(_label('By importance', 'முக்கியத்துவம்')),
                onSelected: (value) => setState(() => _sortByPriority = value),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _taskFilter == null || _taskFilter == 'by_priority',
                label: Text(_label('All', 'அனைத்தும்')),
                onSelected: (_) => setState(() => _taskFilter = null),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _taskFilter == 'today',
                label: Text(_label('Today', 'இன்று')),
                onSelected: (_) => setState(() {
                  _taskFilter = 'today';
                  _sortByPriority = false;
                }),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _taskFilter == 'priority_high',
                label: Text(_label('High', 'அதிகம்')),
                onSelected: (_) => setState(() => _taskFilter = 'priority_high'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _taskFilter == 'priority_medium',
                label: Text(_label('Medium', 'நடுத்தரம்')),
                onSelected: (_) => setState(() => _taskFilter = 'priority_medium'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _taskFilter == 'priority_low',
                label: Text(_label('Low', 'குறைவு')),
                onSelected: (_) => setState(() => _taskFilter = 'priority_low'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: _taskFilter == 'shopping',
                avatar: const Icon(Icons.shopping_cart_outlined, size: 16),
                label: Text(_label('Shopping', 'ஷாப்பிங்')),
                onSelected: (_) => setState(() => _taskFilter = 'shopping'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_taskFilter == 'shopping') ...[
          _organizedShoppingCard(),
          const SizedBox(height: 10),
        ],
        Expanded(
          child: tasks.isEmpty
              ? _emptyCard()
              : ListView.separated(
                  itemCount: tasks.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _taskTile(tasks[index]),
                ),
        ),
      ],
    );
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return const Color(0xFFDC2626);
      case 'low':
        return const Color(0xFF0F766E);
      default:
        return const Color(0xFFD97706);
    }
  }

  Widget _taskTile(TodoTask task) {
    final priorityColor = _priorityColor(task.priority);
    final hasSteps = task.hasSubtasks;
    return Card(
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: Checkbox(
              value: task.completed,
              onChanged: (value) =>
                  _setTaskCompleted(task, completed: value ?? false),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    task.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration: task.completed ? TextDecoration.lineThrough : null,
                      color: task.completed ? Colors.blueGrey : const Color(0xFF14213D),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: priorityColor.withAlpha(31),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    task.priority,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: priorityColor,
                    ),
                  ),
                ),
              ],
            ),
            subtitle: Row(
              children: [
                Expanded(
                  child: Text([
                    task.category,
                    if (task.dueAt != null) DateFormat('MMM d · h:mm a').format(task.dueAt!),
                    if (task.repeatWeekday != null) 'Repeats weekly',
                    if (task.repeatIntervalHours != null)
                      task.repeatIntervalHours == 24
                          ? 'Repeats daily'
                          : 'Repeats every ${task.repeatIntervalHours}h',
                    if (hasSteps)
                      '${task.completedSubtasksCount}/${task.subtasks.length} steps',
                  ].join(' · ')),
                ),
                if (!task.completed &&
                    task.dueAt != null &&
                    task.dueAt!.isAfter(DateTime.now()))
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      size: 16,
                      color: Color(0xFF8B5CF6),
                    ),
                  ),
              ],
            ),
            trailing: PopupMenuButton<String>(
              tooltip: 'Task actions',
              icon: const Icon(Icons.more_horiz),
              onSelected: (action) {
                if (action == 'delete') {
                  unawaited(_confirmDelete(task.title));
                } else if (action == 'breakdown') {
                  unawaited(_breakDownTask(task));
                } else if (action == 'add_step') {
                  unawaited(_promptAddSubtask(task));
                } else {
                  unawaited(_setTaskPriority(task, action));
                }
              },
              itemBuilder: (context) => [
                for (final level in TodoTask.priorities)
                  PopupMenuItem<String>(
                    value: level,
                    child: Row(
                      children: [
                        Icon(
                          task.priority == level
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 18,
                          color: _priorityColor(level),
                        ),
                        const SizedBox(width: 8),
                        Text('$level priority'),
                      ],
                    ),
                  ),
                const PopupMenuDivider(),
                PopupMenuItem<String>(
                  value: 'breakdown',
                  child: Row(
                    children: [
                      const Icon(Icons.account_tree_outlined, size: 18, color: Color(0xFF2563EB)),
                      const SizedBox(width: 8),
                      Text(
                        hasSteps
                            ? _label('Refresh steps', 'படிகளை புதுப்பி')
                            : _label('Break into steps', 'படிகளாக பிரி'),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'add_step',
                  child: Row(
                    children: [
                      const Icon(Icons.add_task_rounded, size: 18, color: Color(0xFF0F766E)),
                      const SizedBox(width: 8),
                      Text(_label('Add step', 'படி சேர்')),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 18, color: Color(0xFFDC2626)),
                      SizedBox(width: 8),
                      Text('Delete task'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (hasSteps) ...[
            const Divider(height: 1, indent: 16, endIndent: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 12, 8),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      value: task.completedSubtasksCount / task.subtasks.length,
                      backgroundColor: const Color(0xFFE7EEF9),
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final step in task.subtasks)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _toggleSubtask(
                        task,
                        step,
                        completed: !step.completed,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Checkbox(
                              value: step.completed,
                              visualDensity: VisualDensity.compact,
                              onChanged: (value) => _toggleSubtask(
                                task,
                                step,
                                completed: value ?? false,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                step.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  decoration: step.completed
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: step.completed
                                      ? Colors.blueGrey
                                      : const Color(0xFF334155),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _promptAddSubtask(task),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(_label('Add step', 'படி சேர்')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _progressPage() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekEnd = today.add(const Duration(days: 7));
    final weekTasks = _tasks.where((task) =>
        task.dueAt != null &&
        !task.dueAt!.isBefore(today) &&
        task.dueAt!.isBefore(weekEnd));
    final completed = weekTasks.where((task) => task.completed).length;
    final total = weekTasks.length;
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _label('Weekly plan & progress', 'வார திட்டம் & முன்னேற்றம்'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _planEntireWeek,
              icon: const Icon(Icons.date_range_rounded, size: 18),
              label: Text(_label('Plan week', 'வார திட்டம்')),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _createStudyTimetable,
            icon: const Icon(Icons.menu_book_rounded, size: 18),
            label: Text(_label('Create study timetable', 'படிப்பு அட்டவணை உருவாக்கு')),
          ),
        ),
        if (_studyTimetable.isNotEmpty) ...[
          const SizedBox(height: 12),
          _studyTimetableCard(),
        ],
        const SizedBox(height: 12),
        _dailyProgressCard(),
        const SizedBox(height: 12),
        _dailyTrendCard(),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$completed of $total tasks completed (next 7 days)', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 10,
                    value: total == 0 ? 0 : completed / total,
                    backgroundColor: const Color(0xFFE7EEF9),
                    color: const Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(height: 10),
                Text(total == 0 ? 'Tap "Plan week" or add dated tasks to build your weekly plan.' : '${(completed * 100 / total).round()}% complete'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ...List.generate(7, (index) {
          final day = today.add(Duration(days: index));
          final daily = _tasks
              .where((task) =>
                  task.dueAt != null &&
                  task.dueAt!.year == day.year &&
                  task.dueAt!.month == day.month &&
                  task.dueAt!.day == day.day)
              .toList()
            ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
          final count = daily.length;
          final done = daily.where((task) => task.completed).length;
          final dayLabel = index == 0
              ? 'Today · ${DateFormat('EEEE, MMM d').format(day)}'
              : index == 1
                  ? 'Tomorrow · ${DateFormat('EEEE, MMM d').format(day)}'
                  : DateFormat('EEEE, MMM d').format(day);
          return Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    title: Text(dayLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('$done completed · $count scheduled'),
                    trailing: Icon(
                      done == count && count > 0 ? Icons.check_circle : Icons.circle_outlined,
                      color: done == count && count > 0 ? Colors.green : Colors.blueGrey,
                    ),
                  ),
                  if (daily.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Column(
                        children: [
                          for (final task in daily)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: _priorityColor(task.priority),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      task.title,
                                      style: TextStyle(
                                        fontSize: 13,
                                        decoration: task.completed
                                            ? TextDecoration.lineThrough
                                            : null,
                                        color: task.completed
                                            ? Colors.blueGrey
                                            : const Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    DateFormat('h:mm a').format(task.dueAt!),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _organizedShoppingCard() {
    final groups = _shoppingOrganizer.organize(_tasks);
    if (groups.isEmpty) return const SizedBox.shrink();
    return Card(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.local_grocery_store_rounded,
                      color: Color(0xFF0F766E), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _shoppingOrganizer.summaryText(groups, isTamil: _isTamil),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF14213D),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final group in groups) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  child: Text(
                    '${group.aisle} (${group.items.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in group.items)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(item.name, style: const TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _studyTimetableCard() {
    final grouped = <DateTime, List<StudyBlock>>{};
    for (final block in _studyTimetable) {
      final day = DateTime(block.start.year, block.start.month, block.start.day);
      grouped.putIfAbsent(day, () => []).add(block);
    }
    final days = grouped.keys.toList()..sort();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.menu_book_rounded, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _label('Study timetable', 'படிப்பு அட்டவணை'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton.icon(
                  onPressed: _applyStudyTimetableToTasks,
                  icon: const Icon(Icons.add_task_rounded, size: 18),
                  label: Text(_label('Add to tasks', 'பணிகளில் சேர்')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final day in days) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  DateFormat('EEEE, MMM d').format(day),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF14213D),
                  ),
                ),
              ),
              for (final block in grouped[day]!)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: (block.type == 'revision'
                                  ? const Color(0xFF0F766E)
                                  : const Color(0xFF2563EB))
                              .withAlpha(28),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          block.type == 'revision'
                              ? _label('Revision', 'மீள்பார்வை')
                              : _label('Study', 'படிப்பு'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: block.type == 'revision'
                                ? const Color(0xFF0F766E)
                                : const Color(0xFF2563EB),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          block.subject,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Text(
                        '${DateFormat('h:mm a').format(block.start)} – ${DateFormat('h:mm a').format(block.end)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _settingsPage() => ListView(
        children: [
          Text('Settings', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.translate_rounded, color: Color(0xFF2563EB)),
              title: const Text('Voice language'),
              subtitle: Text(_isTamil ? 'Tamil · தமிழ்' : 'English'),
              trailing: DropdownButton<String>(
                value: _language,
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'ta', child: Text('தமிழ்')),
                ],
                onChanged: (value) async {
                  if (value == null) return;
                  setState(() => _language = value);
                  await _tts.setLanguage(value == 'ta' ? 'ta-IN' : 'en-US');
                },
              ),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.storage_rounded, color: Color(0xFF10B981)),
              title: Text('On-device task storage'),
              subtitle: Text('Tasks stay on this device. No account required.'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.notifications_active_outlined, color: Color(0xFF8B5CF6)),
              title: const Text('Task reminders'),
              subtitle: const Text('Scheduled on Android for tasks with a future due time.'),
              trailing: TextButton(
                onPressed: _createRemindersForPending,
                child: Text(_label('Remind pending', 'நினைவூட்டு')),
              ),
            ),
          ),
        ],
      );

  Widget _commandBar() => Row(
        children: [
          Expanded(
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.send,
              onSubmitted: (value) => _runCommand(value, manual: true),
              decoration: InputDecoration(
                hintText: _label('Type a task or voice command…', 'பணி அல்லது குரல் கட்டளையை உள்ளிடவும்…'),
                prefixIcon: const Icon(Icons.edit_outlined),
                suffixIcon: IconButton(
                  onPressed: () => _runCommand(_input.text, manual: true),
                  icon: const Icon(Icons.send_rounded, color: Color(0xFF2563EB)),
                  tooltip: 'Add task',
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            onPressed: _startListening,
            style: IconButton.styleFrom(
              backgroundColor: _listening ? Colors.red : const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              minimumSize: const Size(54, 54),
            ),
            icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_none_rounded),
            tooltip: _listening ? 'Stop listening' : 'Voice input',
          ),
        ],
      );

  Widget _emptyCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Center(
            child: Column(
              children: [
                const Icon(Icons.checklist_rounded, color: Color(0xFF94A3B8), size: 36),
                const SizedBox(height: 10),
                Text(_label('Nothing here yet. Add a task by voice or text.', 'இங்கே பணிகள் இல்லை. குரல் அல்லது எழுத்து மூலம் சேர்க்கவும்.')),
              ],
            ),
          ),
        ),
      );
}
