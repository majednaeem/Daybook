import 'package:material_ui/material_ui.dart';

import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// What the form gives back when the user taps Save (or Delete).
class MoneyFormResult {
  const MoneyFormResult({
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.date,
    required this.note,
    this.delete = false,
  });

  final MoneyType type;
  final String amount; // cleaned, e.g. "450" or "99.5"
  final String categoryId;
  final DateTime date;
  final String? note;
  final bool delete;
}

/// Add or edit an expense/income. Pass [record] to edit. Returns null if cancelled.
Future<MoneyFormResult?> showMoneyForm(
  BuildContext context, {
  required AppStrings strings,
  required List<Category> categories,
  required DateTime initialDate,
  MoneyRecord? record,
}) {
  return showModalBottomSheet<MoneyFormResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MoneyForm(
        strings: strings, categories: categories, record: record, initialDate: initialDate),
  );
}

class _MoneyForm extends StatefulWidget {
  const _MoneyForm({
    required this.strings,
    required this.categories,
    required this.initialDate,
    this.record,
  });

  final AppStrings strings;
  final List<Category> categories;
  final DateTime initialDate;
  final MoneyRecord? record;

  @override
  State<_MoneyForm> createState() => _MoneyFormState();
}

class _MoneyFormState extends State<_MoneyForm> {
  final _formKey = GlobalKey<FormState>();
  late MoneyType _type = widget.record?.type ?? MoneyType.expense;
  late final _amount = TextEditingController(text: widget.record?.amount ?? '');
  late String? _categoryId = widget.record?.categoryId;
  late DateTime _date = widget.initialDate;
  late final _note = TextEditingController(text: widget.record?.note ?? '');

  bool get _isEditing => widget.record != null;
  List<Category> get _choices => widget.categories.where((c) => c.type == _type).toList();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _setType(MoneyType type) {
    setState(() {
      _type = type;
      // A Food category can't stay selected when switching to income.
      if (!_choices.any((c) => c.id == _categoryId)) _categoryId = null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final note = _note.text.trim();
    Navigator.of(context).pop(MoneyFormResult(
      type: _type,
      amount: parseAmount(_amount.text)!,
      categoryId: _categoryId!,
      date: _date,
      note: note.isEmpty ? null : note,
    ));
  }

  Future<void> _delete() async {
    final s = widget.strings;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteRecordQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          TextButton(
              key: const Key('confirm-delete'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.delete)),
        ],
      ),
    );
    if (sure == true && mounted) {
      final r = widget.record!;
      Navigator.of(context).pop(MoneyFormResult(
          type: r.type, amount: r.amount, categoryId: r.categoryId, date: r.date, note: r.note, delete: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;
    InputDecoration field(String label) =>
        InputDecoration(labelText: label, border: const OutlineInputBorder());

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg + keyboard),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_isEditing ? s.editRecord : s.addRecord, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: Gap.md),
            SegmentedButton<MoneyType>(
              segments: [
                ButtonSegment(value: MoneyType.expense, label: Text(s.expense)),
                ButtonSegment(value: MoneyType.income, label: Text(s.income)),
              ],
              selected: {_type},
              showSelectedIcon: false,
              onSelectionChanged: (v) => _setType(v.first),
            ),
            const SizedBox(height: Gap.md),
            TextFormField(
              key: const Key('money-amount'),
              controller: _amount,
              autofocus: !_isEditing,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: field(s.amount),
              validator: (v) => parseAmount(v ?? '') == null ? s.amountInvalid : null,
            ),
            const SizedBox(height: Gap.md),
            DropdownButtonFormField<String>(
              key: ValueKey('money-category-$_type'),
              initialValue: _categoryId,
              decoration: field(s.category),
              items: [
                for (final c in _choices)
                  DropdownMenuItem(value: c.id, child: Text(c.name(s.isBengali))),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? s.categoryRequired : null,
            ),
            const SizedBox(height: Gap.md),
            OutlinedButton(
              key: const Key('money-date'),
              onPressed: _pickDate,
              child: Text('${s.date}: ${friendlyDate(_date, s)}'),
            ),
            const SizedBox(height: Gap.md),
            TextFormField(
              key: const Key('money-note'),
              controller: _note,
              maxLength: 500,
              decoration: field(s.noteOptional),
            ),
            const SizedBox(height: Gap.sm),
            FilledButton(
              key: const Key('save-money'),
              onPressed: _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: Text(s.save),
            ),
            if (_isEditing) ...[
              const SizedBox(height: Gap.sm),
              TextButton(
                key: const Key('delete-money'),
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                child: Text(s.delete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
