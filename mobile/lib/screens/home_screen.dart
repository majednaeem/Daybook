import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/formatting.dart';
import '../core/models.dart';
import '../core/strings.dart';
import '../core/reminders.dart';
import '../core/theme.dart';
import 'add/add_sheet.dart';

/// Home: money left this month, a spending chart, income and expense,
/// today's tasks, and a shortcut to ask the AI.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.strings,
    required this.api,
    required this.userName,
    this.refreshKey = 0,
    this.menu,
    this.onOpenTasks,
    this.onOpenFinance,
    this.onAsk,
    this.onAdd,
  });

  final AppStrings strings;
  final ApiClient api;
  final String userName;

  /// When this number changes (you opened the Home tab again), the data reloads.
  final int refreshKey;
  final Widget? menu;
  final VoidCallback? onOpenTasks;
  final VoidCallback? onOpenFinance;
  final VoidCallback? onAsk;

  /// Opens the + sheet in expense or task mode.
  final ValueChanged<AddMode>? onAdd;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ServerStatus _status = ServerStatus.checking;
  MonthSummary? _thisMonth;
  List<MonthTotals> _trend = [];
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
      Reminders.instance.sync(open, title: widget.strings.reminderTitle);
      final today = dateOnly(DateTime.now());
      if (!mounted) return;
      setState(() {
        _thisMonth = summary;
        // Due today or already late.
        _todayTasks = open.where((t) => t.dueDate != null && !dateOnly(t.dueDate!).isAfter(today)).toList();
      });
      final trend = await widget.api.trend(months: 6);
      if (mounted) setState(() => _trend = trend);
    } on ApiException {
      // Home still works without these; the other tabs show the error.
    }
  }

  Future<void> _finish(Task task) async {
    setState(() => _todayTasks = _todayTasks?.where((t) => t.id != task.id).toList());
    try {
      await widget.api.updateTask(task.id, isDone: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.strings.apiError(e))));
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final c = context.nb;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(12)),
                child: Image.asset('assets/branding/daybook_mark.png', fit: BoxFit.contain),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('DayBook', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              ?widget.menu,
            ],
          ),
          const SizedBox(height: 22),
          Text(
            s.hello(widget.userName),
            key: const Key('greeting'),
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, height: 1.2),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Text('${longDate(DateTime.now(), s)}  ·  ', style: TextStyle(fontSize: 12.5, color: c.muted)),
              Flexible(
                child: _StatusLine(status: _status, strings: s, onRetry: _load),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (_thisMonth != null) ..._money(s, c, _thisMonth!),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('home-add-expense'),
                  onPressed: widget.onAdd == null ? null : () => widget.onAdd!(AddMode.expense),
                  icon: const Icon(Icons.add_rounded),
                  label: FittedBox(child: Text(s.addExpense)),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('home-add-task'),
                  onPressed: widget.onAdd == null ? null : () => widget.onAdd!(AddMode.task),
                  icon: const Icon(Icons.task_alt_rounded),
                  label: FittedBox(child: Text(s.newTask)),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                ),
              ),
            ],
          ),
          if (_todayTasks != null) ...[
            const SizedBox(height: 20),
            _TodayCard(tasks: _todayTasks!, strings: s, onFinish: _finish, onSeeAll: widget.onOpenTasks),
          ],
          const SizedBox(height: 14),
          _AskCard(text: s.askExample, onTap: widget.onAsk),
        ],
      ),
    );
  }

  List<Widget> _money(AppStrings s, DayBookColors c, MonthSummary m) {
    final change = _spendingChange();
    final dark = c.onAccent;
    final faded = dark.withValues(alpha: 0.7);
    Widget figure(IconData icon, String label, String amount, Key key) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: dark.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: faded),
                const SizedBox(width: 4),
                Text(label, style: TextStyle(fontSize: 11.5, color: faded)),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amount,
                key: key,
                style: TextStyle(color: dark, fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );

    return [
      Container(
        key: const Key('home-summary'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          gradient: DayBookColors.heroGradient,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(color: c.accent.withValues(alpha: 0.16), blurRadius: 40, offset: const Offset(0, 16)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.leftThisMonth(s.monthLong(DateTime.now().month)),
                    style: TextStyle(fontSize: 13, color: faded, fontWeight: FontWeight.w500),
                  ),
                ),
                Icon(Icons.account_balance_wallet_rounded, size: 20, color: dark),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatMoney(m.balance, s),
                key: const Key('sum-balance'),
                style: TextStyle(fontSize: 36, fontWeight: FontWeight.w600, letterSpacing: -0.5, color: dark),
              ),
            ),
            if (change != null) ...[const SizedBox(height: 6), _ChangePill(change: change, strings: s)],
            const SizedBox(height: 16),
            Row(
              children: [
                figure(Icons.south_west_rounded, s.income, formatMoney(m.income, s), const Key('sum-income')),
                const SizedBox(width: 10),
                figure(
                  Icons.north_east_rounded,
                  s.expense,
                  formatMoney(m.expense, s),
                  const Key('sum-expense'),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  /// How much more (positive) or less (negative) was spent this month than last month, in percent.
  int? _spendingChange() {
    if (_trend.length < 2) return null;
    final now = double.parse(_trend.last.expense);
    final before = double.parse(_trend[_trend.length - 2].expense);
    if (before <= 0) return null;
    return ((now - before) / before * 100).round();
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status, required this.strings, required this.onRetry});

  final ServerStatus status;
  final AppStrings strings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    final (label, color) = switch (status) {
      ServerStatus.checking => (strings.serverChecking, c.stone),
      ServerStatus.online => (strings.serverOnline, c.green),
      ServerStatus.offline => (strings.serverOffline, c.coral),
    };
    return Row(
      children: [
        Icon(Icons.circle, size: 8, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            key: const Key('server-status'),
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
        ),
        if (status == ServerStatus.offline) TextButton(onPressed: onRetry, child: Text(strings.retry)),
      ],
    );
  }
}

class _ChangePill extends StatelessWidget {
  const _ChangePill({required this.change, required this.strings});

  final int change;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final text = strings.spendingVsLastMonth(change);
    final dark = context.nb.onAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: dark.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
      child: Text(
        text,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: dark),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.tasks, required this.strings, required this.onFinish, this.onSeeAll});

  final List<Task> tasks;
  final AppStrings strings;
  final ValueChanged<Task> onFinish;
  final VoidCallback? onSeeAll;

  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final c = context.nb;
    final now = DateTime.now();
    return Column(
      key: const Key('today-tasks'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(s.todayTasks, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ),
            TextButton(
              onPressed: onSeeAll,
              child: Text(s.seeAll, style: TextStyle(color: c.muted)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 8, 10),
                    child: Text(s.nothingDueToday, style: TextStyle(color: c.muted)),
                  ),
                for (final t in tasks.take(_shown))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 32,
                          child: Checkbox(
                            key: Key('home-done-${t.id}'),
                            value: false,
                            onChanged: (_) => onFinish(t),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.title, style: const TextStyle(fontWeight: FontWeight.w500)),
                              Text(
                                [
                                  t.isOverdue(now) ? s.overdue : s.today,
                                  if (t.dueTime != null) '⏰ ${friendlyTime(t.dueTime!, s)}',
                                ].join('  ·  '),
                                style: TextStyle(fontSize: 12, color: t.isOverdue(now) ? c.coral : c.muted),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Icon(Icons.circle, size: 8, color: priorityColor(context, t.priority)),
                        ),
                      ],
                    ),
                  ),
                if (tasks.length > _shown)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 0, 6),
                    child: Text(s.moreTasks(tasks.length - _shown), style: TextStyle(color: c.muted)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AskCard extends StatelessWidget {
  const _AskCard({required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.line),
      ),
      child: InkWell(
        key: const Key('ask-ai'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                child: Icon(Icons.auto_awesome, color: c.onAccent, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text, style: TextStyle(color: c.ink, fontSize: 13.5)),
              ),
              Icon(Icons.chevron_right_rounded, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
