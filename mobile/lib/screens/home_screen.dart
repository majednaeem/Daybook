import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/formatting.dart';
import '../core/models.dart';
import '../core/strings.dart';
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
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(longDate(DateTime.now(), s), style: TextStyle(fontSize: 13, color: c.muted)),
                    Text(s.hello(widget.userName),
                        key: const Key('greeting'),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              ?widget.menu,
            ],
          ),
          const SizedBox(height: 4),
          _StatusLine(status: _status, strings: s, onRetry: _load),
          const SizedBox(height: 16),
          if (_thisMonth != null) ..._money(s, c, _thisMonth!),
          if (_todayTasks != null) ...[
            const SizedBox(height: 12),
            _TodayCard(
              tasks: _todayTasks!,
              strings: s,
              onFinish: _finish,
              onSeeAll: widget.onOpenTasks,
            ),
          ],
          const SizedBox(height: 12),
          _AskCard(text: s.askExample, onTap: widget.onAsk),
        ],
      ),
    );
  }

  List<Widget> _money(AppStrings s, NbotColors c, MonthSummary m) {
    final negative = m.balance.startsWith('-');
    final change = _spendingChange();
    return [
      Text(s.leftThisMonth(s.monthLong(DateTime.now().month)),
          style: TextStyle(fontSize: 13, color: c.muted, fontWeight: FontWeight.w500)),
      const SizedBox(height: 2),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 4,
        children: [
          Text(formatMoney(m.balance, s),
              key: const Key('sum-balance'),
              style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                  color: negative ? c.coral : c.ink)),
          if (change != null) _ChangePill(change: change, strings: s),
        ],
      ),
      if (_trend.length >= 2) ...[
        const SizedBox(height: 6),
        GestureDetector(
          onTap: widget.onOpenFinance,
          child: SizedBox(
            height: 120,
            child: _SpendingChart(
              key: const Key('home-chart'),
              trend: _trend,
              strings: s,
            ),
          ),
        ),
      ],
      const SizedBox(height: 12),
      Row(
        key: const Key('home-summary'),
        children: [
          Expanded(
              child: _FigureCard(
                  label: s.income,
                  amount: formatMoney(m.income, s),
                  amountKey: const Key('sum-income'),
                  color: c.green,
                  ratio: 1)),
          const SizedBox(width: 12),
          Expanded(
              child: _FigureCard(
                  label: s.expense,
                  amount: formatMoney(m.expense, s),
                  amountKey: const Key('sum-expense'),
                  color: c.coral,
                  ratio: _ratio(m.expense, m.income))),
        ],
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

  /// Share of expense out of income, for the little bar (display only).
  double _ratio(String part, String whole) {
    final w = double.parse(whole);
    if (w <= 0) return double.parse(part) > 0 ? 1 : 0;
    return (double.parse(part) / w).clamp(0, 1).toDouble();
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
    return Row(children: [
      Icon(Icons.circle, size: 8, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text(label,
            key: const Key('server-status'), style: TextStyle(fontSize: 12.5, color: c.muted)),
      ),
      if (status == ServerStatus.offline)
        TextButton(onPressed: onRetry, child: Text(strings.retry)),
    ]);
  }
}

class _ChangePill extends StatelessWidget {
  const _ChangePill({required this.change, required this.strings});

  final int change;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    // Spending less than last month is good news (green).
    final good = change <= 0;
    final text = strings.spendingVsLastMonth(change);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: good ? c.greenSoft : c.coralSoft, borderRadius: BorderRadius.circular(99)),
      child: Text(text,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w600, color: good ? c.green : c.coral)),
    );
  }
}

class _FigureCard extends StatelessWidget {
  const _FigureCard({
    required this.label,
    required this.amount,
    required this.amountKey,
    required this.color,
    required this.ratio,
  });

  final String label;
  final String amount;
  final Key amountKey;
  final Color color;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12.5, color: c.muted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(amount,
                  key: amountKey, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio, minHeight: 5, color: color, backgroundColor: c.soft),
            ),
          ],
        ),
      ),
    );
  }
}

/// Spending of the last months as a smooth amber line.
class _SpendingChart extends StatelessWidget {
  const _SpendingChart({super.key, required this.trend, required this.strings});

  final List<MonthTotals> trend;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    final s = strings;
    final last = trend.last;
    return Stack(
      children: [
        Positioned.fill(
          top: 22,
          bottom: 18,
          child: CustomPaint(
            painter: _LinePainter(
              values: [for (final m in trend) double.parse(m.expense)],
              line: c.amber,
              grid: c.line,
              dotRing: c.background,
            ),
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: c.card,
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(10)),
            child: Text('${s.monthShort(last.month.month)} · ${formatMoney(last.expense, s)} ${s.spent}',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final m in trend)
                Text(s.monthShort(m.month.month), style: TextStyle(fontSize: 10.5, color: c.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.values, required this.line, required this.grid, required this.dotRing});

  final List<double> values;
  final Color line;
  final Color grid;
  final Color dotRing;

  @override
  void paint(Canvas canvas, Size size) {
    final top = values.fold<double>(0, math.max);
    final maxV = top <= 0 ? 1.0 : top * 1.15;
    final dash = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final y in [size.height * 0.3, size.height * 0.7]) {
      for (double x = 0; x < size.width; x += 7) {
        canvas.drawLine(Offset(x, y), Offset(x + 3, y), dash);
      }
    }
    final pad = 8.0;
    final step = (size.width - pad * 2) / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(pad + i * step, size.height - (values[i] / maxV) * size.height)
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [line.withValues(alpha: 0.28), line.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(points.last, 6, Paint()..color = dotRing);
    canvas.drawCircle(points.last, 4.5, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values || old.line != line;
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
    return Card(
      key: const Key('today-tasks'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                  child: Text(s.todayTasks, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              TextButton(onPressed: onSeeAll, child: Text(s.seeAll, style: TextStyle(color: c.muted))),
            ]),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10, right: 8),
                child: Text(s.nothingDueToday, style: TextStyle(color: c.muted)),
              ),
            for (final t in tasks.take(_shown))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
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
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(t.isOverdue(now) ? s.overdue : s.today,
                          style: TextStyle(fontSize: 12, color: t.isOverdue(now) ? c.coral : c.muted)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(Icons.circle, size: 8, color: priorityColor(context, t.priority)),
                  ),
                ]),
              ),
            if (tasks.length > _shown)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 0, 6),
                child: Text(s.moreTasks(tasks.length - _shown), style: TextStyle(color: c.muted)),
              ),
          ],
        ),
      ),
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
      color: c.ink,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('ask-ai'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Icon(Icons.auto_awesome, color: c.amber, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(color: c.onInk, fontSize: 13.5))),
            Icon(Icons.chevron_right_rounded, color: c.onInk.withValues(alpha: 0.6)),
          ]),
        ),
      ),
    );
  }
}
