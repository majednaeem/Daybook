import 'package:material_ui/material_ui.dart';

import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// One task card: checkbox, title, priority and due date.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.strings,
    required this.onToggle,
    required this.onTap,
  });

  final Task task;
  final AppStrings strings;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final overdue = task.isOverdue(DateTime.now());

    return Card(
      key: Key('task-${task.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.sm),
          child: Row(
            children: [
              Checkbox(
                key: Key('toggle-${task.id}'),
                value: task.isDone,
                onChanged: (_) => onToggle(),
              ),
              const SizedBox(width: Gap.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: text.bodyLarge?.copyWith(
                        decoration: task.isDone ? TextDecoration.lineThrough : null,
                        color: task.isDone ? scheme.outline : null,
                      ),
                    ),
                    const SizedBox(height: Gap.xs),
                    Row(
                      children: [
                        PriorityBadge(priority: task.priority, strings: strings),
                        if (task.dueDate != null) ...[
                          const SizedBox(width: Gap.sm),
                          Text(
                            overdue
                                ? '${strings.overdue} · ${friendlyDate(task.dueDate!, strings)}'
                                : friendlyDate(task.dueDate!, strings),
                            style: text.bodySmall?.copyWith(
                              color: overdue ? scheme.error : scheme.outline,
                              fontWeight: overdue ? FontWeight.w600 : null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small coloured label: Low / Medium / High.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge({super.key, required this.priority, required this.strings});

  final Priority priority;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (priority) {
      Priority.high => scheme.error,
      Priority.medium => scheme.primary,
      Priority.low => scheme.outline,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        strings.priorityName(priority),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}
