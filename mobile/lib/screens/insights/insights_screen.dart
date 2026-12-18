import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// Chart colors. Blue and orange stay distinct for colour-blind readers too.
/// Each mode has its own tuned shade (not an automatic flip).
class ChartColors {
  /// Blue: income, and the single-series category bars.
  static Color income(BuildContext c) => _dark(c) ? const Color(0xFF338CED) : const Color(0xFF257DE0);
  /// Orange: expense.
  static Color expense(BuildContext c) => _dark(c) ? const Color(0xFFE76624) : const Color(0xFFF47230);
  static bool _dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
}

/// Only for drawing bar lengths. Shown numbers always use the exact text from the server.
double _size(String amount) => double.tryParse(amount) ?? 0;

/// Spending by category (one month) and income vs expense for the last 6 months.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key, required this.strings, required this.api, this.refreshKey = 0});

  final AppStrings strings;
  final ApiClient api;
  final int refreshKey;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  MonthSummary? _summary;
  List<MonthTotals>? _trend;
  int? _pickedMonth; // index in _trend the user tapped
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(InsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) _load();
  }

  Future<void> _load() async {
    try {
      final summary = await widget.api.monthSummary(_month);
      final trend = await widget.api.trend();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _trend = trend;
        _pickedMonth ??= trend.length - 1;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = widget.strings.apiError(e));
    }
  }

  void _changeMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final text = Theme.of(context).textTheme;

    final List<Widget> body;
    if (_error != null) {
      body = [
        Text(_error!, textAlign: TextAlign.center),
        TextButton(onPressed: _load, child: Text(s.retry)),
      ];
    } else if (_summary == null || _trend == null) {
      body = const [Center(child: Padding(padding: EdgeInsets.all(Gap.lg), child: CircularProgressIndicator()))];
    } else {
      body = [
        Text(s.spendingByCategory, style: text.titleMedium),
        const SizedBox(height: Gap.sm),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: _CategoryBars(summary: _summary!, strings: s),
          ),
        ),
        const SizedBox(height: Gap.lg),
        Text(s.lastSixMonths, style: text.titleMedium),
        const SizedBox(height: Gap.sm),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: _TrendChart(
              trend: _trend!,
              strings: s,
              picked: _pickedMonth,
              onPick: (i) => setState(() => _pickedMonth = i),
            ),
          ),
        ),
      ];
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(Gap.md),
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('insights-prev-month'),
                tooltip: s.previousMonth,
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(monthTitle(_month, s),
                    key: const Key('insights-month'), textAlign: TextAlign.center, style: text.titleMedium),
              ),
              IconButton(
                tooltip: s.nextMonth,
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          ...body,
        ],
      ),
    );
  }
}

/// One horizontal bar per category, biggest first, each labelled with its amount and share.
class _CategoryBars extends StatelessWidget {
  const _CategoryBars({required this.summary, required this.strings});

  final MonthSummary summary;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final rows = summary.byCategory;
    if (rows.isEmpty) return Text(s.noSpendingYet, key: const Key('no-spending'));

    final total = _size(summary.expense);
    final biggest = rows.map((r) => _size(r.total)).reduce((a, b) => a > b ? a : b);
    final track = Theme.of(context).colorScheme.surfaceContainerHighest;
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );

    return Column(
      children: [
        for (final r in rows)
          Padding(
            key: Key('cat-bar-${r.nameEn}'),
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s.isBengali ? r.nameBn : r.nameEn)),
                    Text(formatMoney(r.total, s), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: Gap.xs),
                LayoutBuilder(
                  builder: (context, box) => Stack(
                    children: [
                      Container(
                        height: 8,
                        decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(4)),
                      ),
                      Container(
                        height: 8,
                        width: biggest == 0 ? 0 : box.maxWidth * _size(r.total) / biggest,
                        decoration: BoxDecoration(
                          color: ChartColors.income(context),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.percentOfSpending(total == 0 ? '0' : (_size(r.total) * 100 / total).round().toString()),
                  style: muted,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Two bars per month (income, expense). Tap a month to see its exact numbers.
class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.trend, required this.strings, required this.picked, required this.onPick});

  final List<MonthTotals> trend;
  final AppStrings strings;
  final int? picked;
  final ValueChanged<int> onPick;

  static const double _height = 140;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final incomeColor = ChartColors.income(context);
    final expenseColor = ChartColors.expense(context);
    var top = 0.0;
    for (final m in trend) {
      top = [top, _size(m.income), _size(m.expense)].reduce((a, b) => a > b ? a : b);
    }

    Widget bar(String amount, Color color) => Container(
          width: 12,
          height: top == 0 ? 0 : _height * _size(amount) / top,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        );

    Widget legend(String label, Color color) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: Gap.xs),
            Text(label, style: text.bodySmall),
          ],
        );

    final chosen = picked == null || picked! >= trend.length ? null : trend[picked!];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: Gap.md, children: [legend(s.income, incomeColor), legend(s.expense, expenseColor)]),
        const SizedBox(height: Gap.md),
        SizedBox(
          height: _height + 28,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < trend.length; i++)
                Expanded(
                  child: InkWell(
                    key: Key('trend-$i'),
                    onTap: () => onPick(i),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      decoration: BoxDecoration(
                        color: i == picked ? scheme.surfaceContainerHighest.withValues(alpha: 0.6) : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              bar(trend[i].income, incomeColor),
                              const SizedBox(width: 2),
                              bar(trend[i].expense, expenseColor),
                            ],
                          ),
                          Container(height: 1, color: scheme.outlineVariant),
                          const SizedBox(height: Gap.xs),
                          Text(s.monthShort(trend[i].month.month), style: text.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gap.md),
        if (chosen == null)
          Text(s.tapAMonth, style: text.bodySmall)
        else
          Column(
            key: const Key('trend-details'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(monthTitle(chosen.month, s), style: text.titleSmall),
              const SizedBox(height: Gap.xs),
              Text('${s.income}: ${formatMoney(chosen.income, s)}'),
              Text('${s.expense}: ${formatMoney(chosen.expense, s)}'),
            ],
          ),
      ],
    );
  }
}
