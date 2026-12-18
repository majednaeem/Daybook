import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import 'task_form_sheet.dart';
import 'task_tile.dart';

/// The Tasks tab: open and finished tasks, add with +, tap to edit, tick to finish.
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

  Future<void> _add() async {
    final result = await showTaskForm(context, strings: widget.strings);
    if (result == null) return; // closed without saving
    await _change(() => widget.api.createTask(
          title: result.title,
          priority: result.priority,
          dueDate: result.dueDate,
        ));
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
        ));
  }

  Future<void> _toggleDone(Task task) async {
    // Remove it from this list right away so the tap feels instant.
    setState(() => _tasks = _tasks.where((t) => t.id != task.id).toList());
    await _change(() => widget.api.updateTask(task.id, isDone: !task.isDone));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        key: const Key('add-task'),
        heroTag: null, // several tabs have a + button; without this Flutter's page animation crashes
        tooltip: s.addTask,
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, Gap.sm),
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
          Expanded(child: _body(s)),
        ],
      ),
    );
  }

  Widget _body(AppStrings s) {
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
          child: Text(_showDone ? s.noDoneTasks : s.noOpenTasks,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.outline)),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, 96),
        itemCount: _tasks.length,
        separatorBuilder: (_, _) => const SizedBox(height: Gap.sm),
        itemBuilder: (context, i) => TaskTile(
          task: _tasks[i],
          strings: s,
          onToggle: () => _toggleDone(_tasks[i]),
          onTap: () => _edit(_tasks[i]),
        ),
      ),
    );
  }
}
