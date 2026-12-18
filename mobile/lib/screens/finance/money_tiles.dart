import 'package:material_ui/material_ui.dart';

import '../../core/category_look.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// Green for money coming in, coral for money going out.
Color moneyColor(BuildContext context, MoneyType type) =>
    type == MoneyType.income ? context.nb.green : context.nb.coral;

/// "1250.50" -> 125050 (whole paisa), so totals are exact.
int centsOf(String amount) {
  final negative = amount.startsWith('-');
  final parts = (negative ? amount.substring(1) : amount).split('.');
  final paisa = parts.length > 1 ? '${parts[1]}00'.substring(0, 2) : '00';
  final value = int.parse(parts[0]) * 100 + int.parse(paisa);
  return negative ? -value : value;
}

String _fromCents(int cents) {
  final negative = cents < 0;
  final v = cents.abs();
  return '${negative ? '-' : ''}${v ~/ 100}.${(v % 100).toString().padLeft(2, '0')}';
}

/// Net of one day's records, like "− ৳320" or "+ ৳4,550".
String dayTotal(List<MoneyRecord> records, AppStrings s) {
  var cents = 0;
  for (final r in records) {
    cents += r.type == MoneyType.income ? centsOf(r.amount) : -centsOf(r.amount);
  }
  final text = formatMoney(_fromCents(cents.abs()), s);
  return cents < 0 ? '− $text' : '+ $text';
}

/// Where the month's money went: a ring chart of spending by category,
/// then income, expense and what is left.
class SpendingCard extends StatelessWidget {
  const SpendingCard({super.key, required this.summary, required this.strings});

  final MonthSummary summary;
  final AppStrings strings;

  static const _maxSlices = 5;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final c = context.nb;
    final total = centsOf(summary.expense);

    // Biggest four categories, the rest folded into "Other".
    final sorted = [...summary.byCategory]..sort((a, b) => centsOf(b.total).compareTo(centsOf(a.total)));
    final slices = <({String name, int cents})>[];
    for (var i = 0; i < sorted.length; i++) {
      final cat = sorted[i];
      if (i < _maxSlices - 1 || sorted.length == _maxSlices) {
        slices.add((name: s.isBengali ? cat.nameBn : cat.nameEn, cents: centsOf(cat.total)));
      } else {
        final rest = sorted.skip(i).fold<int>(0, (sum, x) => sum + centsOf(x.total));
        slices.add((name: s.otherCategories, cents: rest));
        break;
      }
    }

    Widget figure(String label, String amount, Color? color, Key key) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(formatMoney(amount, s),
                    key: key,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
              ),
            ],
          ),
        );

    return Card(
      key: const Key('spending-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (total > 0)
              Row(
                children: [
                  SizedBox(
                    width: 112,
                    height: 112,
                    child: CustomPaint(
                      painter: _RingPainter(
                        parts: [for (final x in slices) x.cents / total],
                        colors: c.series,
                        empty: c.soft,
                      ),
                      child: Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(s.expense, style: TextStyle(fontSize: 11, color: c.muted)),
                          FittedBox(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 22),
                              child: Text(formatMoney(summary.expense, s),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(children: [
                      for (var i = 0; i < slices.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            Icon(Icons.circle, size: 9, color: c.series[i % c.series.length]),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(slices[i].name,
                                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                            Text(_percent(slices[i].cents, total, s),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                    ]),
                  ),
                ],
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  Icon(Icons.donut_large_rounded, color: c.stone),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.noSpendingYet, style: TextStyle(color: c.muted))),
                ]),
              ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            Row(children: [
              figure(s.income, summary.income, c.green, const Key('sum-income')),
              figure(s.expense, summary.expense, c.coral, const Key('sum-expense')),
              figure(s.balance, summary.balance, summary.balance.startsWith('-') ? c.coral : null,
                  const Key('sum-balance')),
            ]),
          ],
        ),
      ),
    );
  }

  String _percent(int part, int total, AppStrings s) {
    final p = '${(part * 100 / total).round()}%';
    return s.isBengali ? toBengaliDigits(p) : p;
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.parts, required this.colors, required this.empty});

  final List<double> parts;
  final List<Color> colors;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 13.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, 6.2832, false, paint..color = empty);
    const gap = 0.04; // small gap between slices
    var start = -1.5708; // top
    for (var i = 0; i < parts.length; i++) {
      final sweep = parts[i] * 6.2832;
      final drawn = parts.length > 1 ? (sweep - gap).clamp(0.0, 6.2832) : sweep;
      canvas.drawArc(rect, start + (parts.length > 1 ? gap / 2 : 0), drawn, false,
          paint..color = colors[i % colors.length]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.parts != parts || old.colors != colors;
}

/// One transaction row: category icon, category and note, and the amount (+ income, − expense).
class MoneyTile extends StatelessWidget {
  const MoneyTile({super.key, required this.record, required this.strings, required this.onTap});

  final MoneyRecord record;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final c = context.nb;
    final sign = record.type == MoneyType.income ? '+' : '−';
    final look = categoryLook(context, record.categoryEn);
    final title = record.note ?? record.categoryName(s.isBengali);
    final subtitle = record.note == null
        ? friendlyDate(record.date, s)
        : '${record.categoryName(s.isBengali)} · ${friendlyDate(record.date, s)}';

    return InkWell(
      key: Key('money-${record.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            IconBadge(icon: look.icon, color: look.color, background: look.background),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.muted)),
                ],
              ),
            ),
            const SizedBox(width: Gap.sm),
            Text('$sign${formatMoney(record.amount, s)}',
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: record.type == MoneyType.income ? c.green : c.coral)),
          ],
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
        ? context.nb.coral
        : ratio >= 0.8
            ? context.nb.amber
            : context.nb.green;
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
