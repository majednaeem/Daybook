import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/reminders.dart';
import '../../core/theme.dart';
import 'task_form_sheet.dart';
import 'task_tile.dart';

/// The Tasks tab: open and finished tasks in groups (overdue, today, this week...),
/// tap to edit, tick to finish. New tasks come from the big + button.
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.strings, required this.api, this.refreshKey = 0});

  final AppStrings strings;
  final ApiClient api;

  /// Reloads when this changes (the tab was opened again).
  final int refreshKey;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  bool _showDone = false; // false = "To do", true = "Done"
  List<Task> _tasks = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Asks the server for the tasks of the selected filter.
  @override
  void didUpdateWidget(TasksScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tasks = await widget.api.listTasks(done: _showDone);
      if (!_showDone) Reminders.instance.sync(tasks, title: widget.strings.reminderTitle);
      if (mounted) setState(() => _tasks = tasks);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = widget.strings.apiError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs a change on the server, then reloads the list. Shows an error if it fails.
  Future<void> _change(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      _showMessage(widget.strings.apiError(e));
    }
    await _load();
  }

  Future<void> _edit(Task task) async {
    final result = await showTaskForm(context, strings: widget.strings, task: task);
    if (result == null) return;
    if (result.delete) {
      await _change(() => widget.api.deleteTask(task.id));
      return;
    }
    await _change(() => widget.api.updateTask(
          task.id,
          title: result.title,
          priority: result.priority,
          dueDate: result.dueDate,
          clearDueDate: result.dueDate == null,
          dueTime: result.dueTime,
          clearDueTime: result.dueTime == null,
        ));
  }

  Future<void> _toggleDone(Task task) async {
    // Remove it from this list right away so the tap feels instant.
    setState(() => _tasks = _tasks.where((t) => t.id != task.id).toList());
    await _change(() => widget.api.updateTask(task.id, isDone: !task.isDone));
  }

  /// The task to show first: overdue or high priority, then the earliest due date.
  Task? get _focus {
    if (_showDone || _tasks.length < 2) return null;
    final now = DateTime.now();
    final urgent = _tasks.where((t) => t.isOverdue(now) || t.priority == Priority.high).toList()
      ..sort((a, b) => (a.dueDate ?? DateTime(9999)).compareTo(b.dueDate ?? DateTime(9999)));
    return urgent.isEmpty ? null : urgent.first;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Column(
      children: [
        ScreenHeader(
          title: s.myTasks,
          actions: [
            if (!_showDone && _tasks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(s.tasksLeft(_tasks.length),
                    style: TextStyle(color: context.nb.muted, fontSize: 13)),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(s.openTasks)),
                ButtonSegment(value: true, label: Text(s.doneTasks)),
              ],
              selected: {_showDone},
              showSelectedIcon: false,
              onSelectionChanged: (selection) {
                setState(() => _showDone = selection.first);
                _load();
              },
            ),
          ),
        ),
        Expanded(child: _body(s)),
      ],
    );
  }

  Widget _body(AppStrings s) {
    final c = context.nb;
    if (_loading && _tasks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: Gap.sm),
          TextButton(onPressed: _load, child: Text(s.retry)),
        ]),
      );
    }
    if (_tasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(_showDone ? Icons.inventory_2_outlined : Icons.wb_sunny_outlined, size: 44, color: c.stone),
            const SizedBox(height: 12),
            Text(_showDone ? s.noDoneTasks : s.noOpenTasks,
                textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
          ]),
        ),
      );
    }
    final focus = _focus;
    final rest = _tasks.where((t) => t.id != focus?.id).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          if (focus != null) ...[
            FocusTaskCard(
              task: focus,
              strings: s,
              onDone: () => _toggleDone(focus),
              onTap: () => _edit(focus),
            ),
            const SizedBox(height: 16),
          ],
          for (final group in groupTasks(rest, s, DateTime.now())) ...[
            SectionLabel(group.title),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < group.tasks.length; i++) ...[
                    if (i > 0) const Divider(indent: 56, endIndent: 16),
                    TaskTile(
                      task: group.tasks[i],
                      strings: s,
                      onToggle: () => _toggleDone(group.tasks[i]),
                      onTap: () => _edit(group.tasks[i]),
                    ),
                  ],
                ]),
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
