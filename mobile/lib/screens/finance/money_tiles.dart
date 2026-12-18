import 'package:material_ui/material_ui.dart';

import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// Green for money coming in, red for money going out.
Color moneyColor(BuildContext context, MoneyType type) =>
    type == MoneyType.income ? Colors.green.shade700 : Theme.of(context).colorScheme.error;

/// Income, expense and balance for the month.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.summary, required this.strings});

  final MonthSummary summary;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    Widget figure(String label, String amount, Color? color, Key key) => Expanded(
          child: Column(
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: Gap.xs),
              Text(formatMoney(amount, s),
                  key: key,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
        );

    final negative = summary.balance.startsWith('-');
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.md, horizontal: Gap.sm),
        child: Row(
          children: [
            figure(s.income, summary.income, moneyColor(context, MoneyType.income), const Key('sum-income')),
            figure(s.expense, summary.expense, moneyColor(context, MoneyType.expense), const Key('sum-expense')),
            figure(s.balance, summary.balance,
                negative ? Theme.of(context).colorScheme.error : null, const Key('sum-balance')),
          ],
        ),
      ),
    );
  }
}

/// One transaction: category, note, date, and the amount (+ for income, − for expense).
class MoneyTile extends StatelessWidget {
  const MoneyTile({super.key, required this.record, required this.strings, required this.onTap});

  final MoneyRecord record;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final text = Theme.of(context).textTheme;
    final sign = record.type == MoneyType.income ? '+' : '−';
    final subtitle = [
      friendlyDate(record.date, s),
      if (record.note != null) record.note!,
    ].join(' · ');

    return Card(
      key: Key('money-${record.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(record.categoryName(s.isBengali), style: text.bodyLarge),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
                  ],
                ),
              ),
              const SizedBox(width: Gap.sm),
              Text('$sign${formatMoney(record.amount, s)}',
                  style: text.titleMedium?.copyWith(
                      color: moneyColor(context, record.type), fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One budget: category, a progress bar, and how much is left (or over).
class BudgetTile extends StatelessWidget {
  const BudgetTile({super.key, required this.budget, required this.strings, required this.onTap});

  final Budget budget;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final scheme = Theme.of(context).colorScheme;
    final ratio = budget.usedRatio;
    // Calm colour until 80% used, amber up to 100%, red when over.
    final color = budget.isOver
        ? scheme.error
        : ratio >= 0.8
            ? Colors.amber.shade800
            : scheme.primary;
    final remainingText = budget.isOver
        ? s.over(formatMoney(budget.remaining.substring(1), s))
        : s.left(formatMoney(budget.remaining, s));

    return Card(
      key: Key('budget-${budget.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text(budget.categoryName(s.isBengali),
                          style: Theme.of(context).textTheme.bodyLarge)),
                  Text(remainingText,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: color, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: Gap.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(height: Gap.xs),
              Text(s.spentOf(formatMoney(budget.spent, s), formatMoney(budget.amount, s)),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline)),
            ],
          ),
        ),
      ),
    );
  }
}
