import 'package:material_ui/material_ui.dart';

import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

class BudgetResult {
  const BudgetResult({required this.categoryId, required this.amount, this.delete = false});

  final String categoryId;
  final String amount;
  final bool delete;
}

/// Set (or change, or delete) a monthly limit for one expense category.
Future<BudgetResult?> showBudgetDialog(
  BuildContext context, {
  required AppStrings strings,
  required List<Category> categories,
  Budget? budget,
}) {
  return showDialog<BudgetResult>(
    context: context,
    builder: (_) => _BudgetDialog(strings: strings, categories: categories, budget: budget),
  );
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.strings, required this.categories, this.budget});

  final AppStrings strings;
  final List<Category> categories;
  final Budget? budget;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  final _formKey = GlobalKey<FormState>();
  late String? _categoryId = widget.budget?.categoryId;
  late final _amount = TextEditingController(text: widget.budget?.amount ?? '');

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, BudgetResult(categoryId: _categoryId!, amount: parseAmount(_amount.text)!));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final editing = widget.budget != null;
    final expenseCategories = widget.categories.where((c) => c.type == MoneyType.expense);

    return AlertDialog(
      title: Text(s.setBudget),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              key: const Key('budget-category'),
              initialValue: _categoryId,
              decoration: InputDecoration(labelText: s.category, border: const OutlineInputBorder()),
              items: [
                for (final c in expenseCategories)
                  DropdownMenuItem(value: c.id, child: Text(c.name(s.isBengali))),
              ],
              // The category of an existing budget can't change; delete it and make a new one instead.
              onChanged: editing ? null : (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? s.categoryRequired : null,
            ),
            const SizedBox(height: Gap.md),
            TextFormField(
              key: const Key('budget-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.monthlyLimit, border: const OutlineInputBorder()),
              validator: (v) => parseAmount(v ?? '') == null ? s.amountInvalid : null,
            ),
          ],
        ),
      ),
      actions: [
        if (editing)
          TextButton(
            key: const Key('delete-budget'),
            onPressed: () => Navigator.pop(
                context, BudgetResult(categoryId: _categoryId!, amount: '0', delete: true)),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: Text(s.delete),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(key: const Key('save-budget'), onPressed: _save, child: Text(s.save)),
      ],
    );
  }
}
