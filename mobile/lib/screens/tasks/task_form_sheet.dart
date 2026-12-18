import 'package:material_ui/material_ui.dart';

import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// What the form gives back when the user taps Save (or Delete).
class TaskFormResult {
  const TaskFormResult({
    required this.title,
    required this.priority,
    required this.dueDate,
    this.delete = false,
  });

  final String title;
  final Priority priority;
  final DateTime? dueDate;
  final bool delete;
}

/// Opens the add/edit form from the bottom of the screen.
/// Pass [task] to edit it; leave it out to add a new one. Returns null if cancelled.
Future<TaskFormResult?> showTaskForm(BuildContext context,
    {required AppStrings strings, Task? task}) {
  return showModalBottomSheet<TaskFormResult>(
    context: context,
    isScrollControlled: true, // lets the sheet move up above the keyboard
    showDragHandle: true,
    builder: (_) => _TaskForm(strings: strings, task: task),
  );
}

class _TaskForm extends StatefulWidget {
  const _TaskForm({required this.strings, this.task});

  final AppStrings strings;
  final Task? task;

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title ?? '');
  late Priority _priority = widget.task?.priority ?? Priority.medium;
  late DateTime? _dueDate = widget.task?.dueDate;

  bool get _isEditing => widget.task != null;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(TaskFormResult(
      title: _title.text.trim(),
      priority: _priority,
      dueDate: _dueDate,
    ));
  }

  Future<void> _delete() async {
    final s = widget.strings;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteTaskQuestion),
        content: Text(widget.task!.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          TextButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (sure == true && mounted) {
      Navigator.of(context).pop(TaskFormResult(
        title: widget.task!.title,
        priority: widget.task!.priority,
        dueDate: widget.task!.dueDate,
        delete: true,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg + keyboard),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_isEditing ? s.editTask : s.addTask,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: Gap.md),
            TextFormField(
              key: const Key('task-title'),
              controller: _title,
              autofocus: !_isEditing,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: s.taskTitle, border: const OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? s.titleRequired : null,
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: Gap.sm),
            Text(s.priority, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: Gap.sm),
            SegmentedButton<Priority>(
              segments: [
                for (final p in Priority.values)
                  ButtonSegment(value: p, label: Text(s.priorityName(p))),
              ],
              selected: {_priority},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _priority = v.first),
            ),
            const SizedBox(height: Gap.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('pick-date'),
                    onPressed: _pickDate,
                    child: Text(_dueDate == null
                        ? s.pickDate
                        : '${s.dueDate}: ${friendlyDate(_dueDate!, s)}'),
                  ),
                ),
                if (_dueDate != null)
                  TextButton(
                    onPressed: () => setState(() => _dueDate = null),
                    child: Text(s.removeDate),
                  ),
              ],
            ),
            const SizedBox(height: Gap.lg),
            FilledButton(
              key: const Key('save-task'),
              onPressed: _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(s.save),
            ),
            if (_isEditing) ...[
              const SizedBox(height: Gap.sm),
              TextButton(
                key: const Key('delete-task'),
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                child: Text(s.delete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
