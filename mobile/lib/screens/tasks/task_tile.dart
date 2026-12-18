import 'package:material_ui/material_ui.dart';

import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../add/add_sheet.dart';

/// One task row: tick box, title, due date and a coloured priority dot.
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
    final c = context.nb;
    final overdue = task.isOverdue(DateTime.now());
    final details = [
      if (task.dueDate != null)
        overdue
            ? '${strings.overdue} · ${friendlyDate(task.dueDate!, strings)}'
            : friendlyDate(task.dueDate!, strings),
      if (task.dueDate != null && task.dueTime != null) '⏰ ${friendlyTime(task.dueTime!, strings)}',
    ];

    return InkWell(
      key: Key('task-${task.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
        child: Row(
          children: [
            Checkbox(key: Key('toggle-${task.id}'), value: task.isDone, onChanged: (_) => onToggle()),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: task.isDone ? FontWeight.w500 : FontWeight.w600,
                      decoration: task.isDone ? TextDecoration.lineThrough : null,
                      color: task.isDone ? c.muted : c.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      PriorityBadge(priority: task.priority, strings: strings),
                      for (final d in details) ...[
                        Text('  ·  ', style: TextStyle(color: c.muted, fontSize: 12)),
                        Flexible(
                          child: Text(
                            d,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: overdue ? c.coral : c.muted,
                              fontWeight: overdue ? FontWeight.w600 : null,
                            ),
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
    );
  }
}

/// A coloured dot and the priority name: ● High
class PriorityBadge extends StatelessWidget {
  const PriorityBadge({super.key, required this.priority, required this.strings});

  final Priority priority;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 8, color: priorityColor(context, priority)),
        const SizedBox(width: 4),
        Text(strings.priorityName(priority), style: TextStyle(fontSize: 12, color: context.nb.muted)),
      ],
    );
  }
}

/// The dark card at the top of Tasks: the most urgent task, with a quick Done button.
class FocusTaskCard extends StatelessWidget {
  const FocusTaskCard({
    super.key,
    required this.task,
    required this.strings,
    required this.onDone,
    required this.onTap,
  });

  final Task task;
  final AppStrings strings;
  final VoidCallback onDone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    final s = strings;
    final overdue = task.isOverdue(DateTime.now());
    final day = task.dueDate == null
        ? s.noDueDate
        : overdue
        ? '${s.overdue} · ${friendlyDate(task.dueDate!, s)}'
        : friendlyDate(task.dueDate!, s);
    final when = task.dueDate != null && task.dueTime != null
        ? '$day · ${friendlyTime(task.dueTime!, s)}'
        : day;
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          gradient: DayBookColors.focusGradient,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF3A4A2A)),
        ),
        child: InkWell(
          key: const Key('focus-task'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(s.mostUrgent, style: TextStyle(fontSize: 12.5, color: c.muted)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: priorityColor(context, task.priority).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        s.priorityName(task.priority),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: priorityColor(context, task.priority),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  task.title,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: c.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  when,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: overdue ? c.coral : c.accent,
                    fontWeight: overdue ? FontWeight.w600 : null,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: Key('focus-done-${task.id}'),
                  onPressed: onDone,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(s.markDone),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Splits tasks into groups for the list: Overdue, Today, Tomorrow, This week, Later, No date.
/// Finished tasks are one group.
List<({String title, List<Task> tasks})> groupTasks(List<Task> tasks, AppStrings s, DateTime now) {
  final today = dateOnly(now);
  final groups = <String, List<Task>>{};
  for (final t in tasks) {
    final String key;
    if (t.isDone) {
      key = s.doneTasks;
    } else if (t.dueDate == null) {
      key = s.noDueDate;
    } else {
      final days = dateOnly(t.dueDate!).difference(today).inDays;
      key = days < 0
          ? s.overdue
          : days == 0
          ? s.today
          : days == 1
          ? s.tomorrow
          : days <= 7
          ? s.thisWeek
          : s.later;
    }
    groups.putIfAbsent(key, () => []).add(t);
  }
  final order = [s.overdue, s.today, s.tomorrow, s.thisWeek, s.later, s.noDueDate, s.doneTasks];
  return [
    for (final k in order)
      if (groups[k] != null) (title: k, tasks: groups[k]!),
  ];
}
