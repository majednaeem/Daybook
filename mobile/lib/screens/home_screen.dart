import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/formatting.dart';
import '../core/models.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import 'finance/money_tiles.dart';

/// Dashboard: greeting, server status, today's tasks and this month's money.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.strings,
    required this.api,
    required this.userName,
    this.refreshKey = 0,
  });

  final AppStrings strings;
  final ApiClient api;
  final String userName;

  /// When this number changes (you opened the Home tab again), the data reloads.
  final int refreshKey;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ServerStatus _status = ServerStatus.checking;
  MonthSummary? _thisMonth;
  List<Task>? _todayTasks;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) _load();
  }

  Future<void> _load() async {
    setState(() => _status = ServerStatus.checking);
    final status = await widget.api.checkHealth();
    if (!mounted) return;
    setState(() => _status = status);
    if (status != ServerStatus.online) return;
    try {
      final summary = await widget.api.monthSummary(DateTime.now());
      final open = await widget.api.listTasks(done: false);
      final today = dateOnly(DateTime.now());
      if (!mounted) return;
      setState(() {
        _thisMonth = summary;
        // Due today or already late.
        _todayTasks = open.where((t) => t.dueDate != null && !dateOnly(t.dueDate!).isAfter(today)).toList();
      });
    } on ApiException {
      // Home still works without these; the other tabs show the error.
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (_status) {
      ServerStatus.checking => (s.serverChecking, scheme.outline),
      ServerStatus.online => (s.serverOnline, Colors.green.shade600),
      ServerStatus.offline => (s.serverOffline, scheme.error),
    };

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(Gap.md),
        children: [
          Text(s.hello(widget.userName),
              key: const Key('greeting'),
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: Gap.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Gap.md),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: Gap.sm),
                  Expanded(child: Text(label, key: const Key('server-status'), style: text.bodyLarge)),
                  if (_status == ServerStatus.offline) TextButton(onPressed: _load, child: Text(s.retry)),
                ],
              ),
            ),
          ),
          if (_todayTasks != null) ...[
            const SizedBox(height: Gap.lg),
            Text(s.todayTasks, style: text.titleMedium),
            const SizedBox(height: Gap.sm),
            _TodayCard(tasks: _todayTasks!, strings: s),
          ],
          if (_thisMonth != null) ...[
            const SizedBox(height: Gap.lg),
            Text(s.thisMonth, style: text.titleMedium),
            const SizedBox(height: Gap.sm),
            SummaryCard(key: const Key('home-summary'), summary: _thisMonth!, strings: s),
          ],
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.tasks, required this.strings});

  final List<Task> tasks;
  final AppStrings strings;

  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    return Card(
      key: const Key('today-tasks'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tasks.isEmpty)
              Padding(padding: const EdgeInsets.all(Gap.md), child: Text(s.nothingDueToday)),
            for (final t in tasks.take(_shown))
              ListTile(
                dense: true,
                leading: Icon(Icons.radio_button_unchecked,
                    color: t.isOverdue(now) ? scheme.error : scheme.primary),
                title: Text(t.title),
                subtitle: t.isOverdue(now)
                    ? Text(s.overdue, style: TextStyle(color: scheme.error))
                    : Text(s.today),
              ),
            if (tasks.length > _shown)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
                child: Text(s.moreTasks(tasks.length - _shown)),
              ),
          ],
        ),
      ),
    );
  }
}
