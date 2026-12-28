import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../models/todo_task.dart';
import '../services/reminder_service.dart';
import '../services/task_repository.dart';
import '../services/voice_command_parser.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repository = TaskRepository();
  final _reminders = ReminderService();
  final _parser = VoiceCommandParser();
  final _speech = stt.SpeechToText();
  final _tts = FlutterTts();
  final _input = TextEditingController();

  List<TodoTask> _tasks = [];
  bool _ready = false;
  bool _listening = false;
  bool _speechAvailable = false;
  String _language = 'en';
  int _tab = 0;
  String? _taskFilter;
  String _search = '';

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
      case CommandType.edit:
        await _editTask(command.target, command.dueAt);
        break;
      case CommandType.list:
        if (command.filter == 'week') {
          setState(() => _tab = 2);
          await _respond(_weeklySummary());
        } else if (command.filter == 'daily_summary') {
          setState(() => _tab = 0);
          await _respond(_dailySummary());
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

  Future<void> _editTask(String? target, DateTime? dueAt) async {
    final task = _findTask(target);
    if (task == null || dueAt == null) {
      _showMessage('I could not find that task or recognize its new date.');
      return;
    }
    final updated = task.copyWith(dueAt: dueAt);
    setState(() {
      _tasks = _tasks.map((item) => item.id == task.id ? updated : item).toList();
    });
    if (!await _saveTasks()) return;
    try {
      await _reminders.cancel(task);
      await _reminders.schedule(updated);
    } catch (error) {
      _showMessage('Task updated, but its reminder could not be rescheduled: $error');
    }
    await _respond('Updated ${task.title} to ${DateFormat.MMMd().format(dueAt)}.');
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
          return !task.completed;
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
      ..sort((a, b) {
        if (a.dueAt == null) return 1;
        if (b.dueAt == null) return -1;
        return a.dueAt!.compareTo(b.dueAt!);
      });
  }

  String _dailySummary() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueToday = _tasks.where((task) =>
        !task.completed &&
        task.dueAt != null &&
        task.dueAt!.year == today.year &&
        task.dueAt!.month == today.month &&
        task.dueAt!.day == today.day).length;
    final pending = _tasks.where((task) => !task.completed).length;
    final completed = _tasks.where((task) => task.completed).length;
    final upcoming = _tasks.where((task) =>
        !task.completed && task.dueAt != null && task.dueAt!.isAfter(now)).length;
    if (_isTamil) {
      return 'இன்று $dueToday பணிகள் உள்ளன. $pending நிலுவையில், $completed முடிந்தவை, $upcoming வரவுள்ளவை.';
    }
    return 'Today: $dueToday due. $pending pending, $completed completed, $upcoming upcoming.';
  }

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
      ..sort((a, b) => (a.dueAt ?? a.createdAt).compareTo(b.dueAt ?? b.createdAt));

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
        const SizedBox(height: 18),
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
        Text(
          _search.isNotEmpty
              ? 'Search results'
              : _taskFilter == 'today'
                  ? "Today's tasks"
                  : _taskFilter == 'tomorrow'
                      ? "Tomorrow's schedule"
                      : _taskFilter == 'pending'
                          ? 'Pending tasks'
                          : _taskFilter == 'completed'
                              ? 'Completed tasks'
                              : 'All tasks',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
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
        const SizedBox(height: 14),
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

  Widget _taskTile(TodoTask task) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: Checkbox(
            value: task.completed,
            onChanged: (value) =>
                _setTaskCompleted(task, completed: value ?? false),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
          ),
          title: Text(
            task.title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              decoration: task.completed ? TextDecoration.lineThrough : null,
              color: task.completed ? Colors.blueGrey : const Color(0xFF14213D),
            ),
          ),
          subtitle: Text([
            task.category,
            task.priority,
            if (task.dueAt != null) DateFormat('MMM d · h:mm a').format(task.dueAt!),
            if (task.repeatWeekday != null) 'Repeats weekly',
          ].join(' · ')),
          trailing: IconButton(
            icon: const Icon(Icons.more_horiz),
            onPressed: () => _confirmDelete(task.title),
            tooltip: 'Delete task',
          ),
        ),
      );

  Widget _progressPage() {
    final now = DateTime.now();
    final startOfWeek = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - DateTime.monday));
    final weekTasks = _tasks.where((task) =>
        task.dueAt != null &&
        !task.dueAt!.isBefore(startOfWeek) &&
        task.dueAt!.isBefore(startOfWeek.add(const Duration(days: 7))));
    final completed = weekTasks.where((task) => task.completed).length;
    final total = weekTasks.length;
    return ListView(
      children: [
        Text('Weekly progress', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$completed of $total tasks completed', style: const TextStyle(fontWeight: FontWeight.w700)),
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
                Text(total == 0 ? 'Add dated tasks to see your weekly progress.' : '${(completed * 100 / total).round()}% complete'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ...List.generate(7, (index) {
          final day = startOfWeek.add(Duration(days: index));
          final daily = _tasks.where((task) =>
              task.dueAt != null &&
              task.dueAt!.year == day.year &&
              task.dueAt!.month == day.month &&
              task.dueAt!.day == day.day);
          final count = daily.length;
          final done = daily.where((task) => task.completed).length;
          return Card(
            child: ListTile(
              title: Text(DateFormat('EEEE, MMM d').format(day)),
              subtitle: Text('$done completed · $count scheduled'),
              trailing: Icon(
                done == count && count > 0 ? Icons.check_circle : Icons.circle_outlined,
                color: done == count && count > 0 ? Colors.green : Colors.blueGrey,
              ),
            ),
          );
        }),
      ],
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
          const Card(
            child: ListTile(
              leading: Icon(Icons.notifications_active_outlined, color: Color(0xFF8B5CF6)),
              title: Text('Task reminders'),
              subtitle: Text('Scheduled on Android for tasks with a future due time.'),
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
