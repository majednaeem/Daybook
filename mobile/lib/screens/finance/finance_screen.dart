import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import 'budget_dialog.dart';
import 'money_form_sheet.dart';
import 'money_tiles.dart';
import '../insights/insights_screen.dart';

/// The Money tab: pick a month, see where the money went, its transactions and its budgets.
/// New transactions come from the big + button.
class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key, required this.strings, required this.api, this.refreshKey = 0});

  final AppStrings strings;
  final ApiClient api;

  /// Reloads when this changes (the tab was opened again).
  final int refreshKey;

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month); // first day of the month
  bool _showBudgets = false;

  List<Category> _categories = [];
  MonthSummary? _summary;
  List<MoneyRecord> _records = [];
  List<Budget> _budgets = [];
  bool _loading = true;
  String? _error;
  MoneyType? _filter; // null = all
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Loads everything this screen shows for the selected month.
  @override
  void didUpdateWidget(FinanceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Categories never change during a session, so they are fetched once.
      if (_categories.isEmpty) _categories = await widget.api.listCategories();
      // These three don't depend on each other, so we ask for them at the same time.
      final results = await Future.wait([
        widget.api.monthSummary(_month),
        widget.api.listMoney(_month),
        widget.api.listBudgets(_month),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as MonthSummary;
        _records = results[1] as List<MoneyRecord>;
        _budgets = results[2] as List<Budget>;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = widget.strings.apiError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changeMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _load();
  }

  Future<void> _change(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(widget.strings.apiError(e))));
      }
    }
    await _load();
  }

  Future<void> _editRecord(MoneyRecord record) async {
    final result = await showMoneyForm(context,
        strings: widget.strings, categories: _categories, record: record, initialDate: record.date);
    if (result == null) return;
    if (result.delete) {
      await _change(() => widget.api.deleteMoney(record.id));
      return;
    }
    await _change(() => widget.api.updateMoney(record.id,
        type: result.type,
        amount: result.amount,
        categoryId: result.categoryId,
        date: result.date,
        note: result.note));
  }

  Future<void> _addOrEditBudget([Budget? budget]) async {
    final result = await showBudgetDialog(context,
        strings: widget.strings, categories: _categories, budget: budget);
    if (result == null) return;
    if (result.delete) {
      await _change(() => widget.api.deleteBudget(budget!.id));
      return;
    }
    await _change(() => widget.api
        .setBudget(categoryId: result.categoryId, month: _month, amount: result.amount));
  }

  void _openInsights() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(widget.strings.insights)),
        body: InsightsScreen(strings: widget.strings, api: widget.api),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(children: [
              Expanded(
                  child: Text(s.moneyTitle,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700))),
              OutlinedButton.icon(
                key: const Key('open-insights'),
                onPressed: _openInsights,
                icon: const Icon(Icons.insights_rounded, size: 18),
                label: Text(s.insights),
              ),
            ]),
          ),
          _monthSwitcher(s),
          const SizedBox(height: 8),
          if (_summary != null) SpendingCard(summary: _summary!, strings: s),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(s.records)),
                ButtonSegment(value: true, label: Text(s.budgets)),
              ],
              selected: {_showBudgets},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _showBudgets = v.first),
            ),
          ),
          const SizedBox(height: 12),
          if (!_showBudgets && _records.isNotEmpty) ...[
            TextField(
              key: const Key('money-search'),
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: s.searchMoney,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(99)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: context.nb.line)),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final (value, label) in [(null, s.all), (MoneyType.expense, s.expense), (MoneyType.income, s.income)])
                ChoiceChip(
                  key: Key('filter-${value?.name ?? 'all'}'),
                  label: Text(label),
                  selected: _filter == value,
                  labelStyle: TextStyle(
                      color: _filter == value ? context.nb.onAccent : context.nb.ink, fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => _filter = value),
                ),
            ]),
            const SizedBox(height: 8),
          ],
          ..._listItems(s),
        ],
      ),
    );
  }

  Widget _monthSwitcher(AppStrings s) {
    return Row(
      children: [
        IconButton(
          key: const Key('prev-month'),
          tooltip: s.previousMonth,
          onPressed: () => _changeMonth(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(monthTitle(_month, s),
              key: const Key('month-title'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
        ),
        IconButton(
          key: const Key('next-month'),
          tooltip: s.nextMonth,
          onPressed: () => _changeMonth(1),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  List<Widget> _listItems(AppStrings s) {
    final c = context.nb;
    if (_loading && _summary == null) {
      return const [Center(child: Padding(padding: EdgeInsets.all(Gap.lg), child: CircularProgressIndicator()))];
    }
    if (_error != null) {
      return [
        Text(_error!, textAlign: TextAlign.center),
        TextButton(onPressed: _load, child: Text(s.retry)),
      ];
    }
    final hint = TextStyle(color: c.muted);
    if (_showBudgets) {
      return [
        if (_budgets.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(s.noBudgets, textAlign: TextAlign.center, style: hint),
          ),
        for (final b in _budgets)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: BudgetTile(budget: b, strings: s, onTap: () => _addOrEditBudget(b)),
          ),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          key: const Key('add-budget'),
          onPressed: _categories.isEmpty ? null : _addOrEditBudget,
          icon: const Icon(Icons.add_rounded),
          label: Text(s.setBudget),
        ),
      ];
    }
    if (_records.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(s.noRecords, textAlign: TextAlign.center, style: hint),
        ),
      ];
    }
    final shown = _records.where((r) {
      if (_filter != null && r.type != _filter) return false;
      if (_search.isEmpty) return true;
      return [r.note ?? '', r.categoryEn, r.categoryBn].any((t) => t.toLowerCase().contains(_search));
    }).toList();
    if (shown.isEmpty) return [Text(s.nothingFound, textAlign: TextAlign.center, style: hint)];

    final days = <DateTime, List<MoneyRecord>>{};
    for (final r in shown) {
      days.putIfAbsent(dateOnly(r.date), () => []).add(r);
    }
    return [
      for (final MapEntry(key: day, value: records) in days.entries) ...[
        SectionLabel(friendlyDate(day, s), trailing: dayTotal(records, s)),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              for (var i = 0; i < records.length; i++) ...[
                if (i > 0) const Divider(indent: 68, endIndent: 16),
                MoneyTile(record: records[i], strings: s, onTap: () => _editRecord(records[i])),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }
}
