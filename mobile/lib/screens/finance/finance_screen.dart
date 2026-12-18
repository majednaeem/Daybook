import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import 'budget_dialog.dart';
import 'money_form_sheet.dart';
import 'money_tiles.dart';

/// The Finance tab: pick a month, see its totals, its transactions and its budgets.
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

  Future<void> _addRecord() async {
    // New records default to today if we're looking at this month, else the 1st of that month.
    final now = DateTime.now();
    final isThisMonth = now.year == _month.year && now.month == _month.month;
    final result = await showMoneyForm(context,
        strings: widget.strings,
        categories: _categories,
        initialDate: isThisMonth ? dateOnly(now) : _month);
    if (result == null) return;
    await _change(() => widget.api.createMoney(
        type: result.type,
        amount: result.amount,
        categoryId: result.categoryId,
        date: result.date,
        note: result.note));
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

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        key: const Key('add-money'),
        heroTag: null,
        tooltip: _showBudgets ? s.setBudget : s.addRecord,
        onPressed: _categories.isEmpty ? null : (_showBudgets ? _addOrEditBudget : _addRecord),
        child: const Icon(Icons.add),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, 96),
          children: [
            _monthSwitcher(s),
            const SizedBox(height: Gap.sm),
            if (_summary != null) SummaryCard(summary: _summary!, strings: s),
            const SizedBox(height: Gap.md),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(s.records)),
                ButtonSegment(value: true, label: Text(s.budgets)),
              ],
              selected: {_showBudgets},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _showBudgets = v.first),
            ),
            const SizedBox(height: Gap.md),
            ..._listItems(s),
          ],
        ),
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
    if (_loading && _summary == null) {
      return const [Center(child: Padding(padding: EdgeInsets.all(Gap.lg), child: CircularProgressIndicator()))];
    }
    if (_error != null) {
      return [
        Text(_error!, textAlign: TextAlign.center),
        TextButton(onPressed: _load, child: Text(s.retry)),
      ];
    }
    final hint = TextStyle(color: Theme.of(context).colorScheme.outline);
    if (_showBudgets) {
      if (_budgets.isEmpty) return [Text(s.noBudgets, textAlign: TextAlign.center, style: hint)];
      return [
        for (final b in _budgets)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: BudgetTile(budget: b, strings: s, onTap: () => _addOrEditBudget(b)),
          ),
      ];
    }
    if (_records.isEmpty) return [Text(s.noRecords, textAlign: TextAlign.center, style: hint)];
    return [
      for (final r in _records)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.sm),
          child: MoneyTile(record: r, strings: s, onTap: () => _editRecord(r)),
        ),
    ];
  }
}
