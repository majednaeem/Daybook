import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/category_look.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/reminders.dart';
import '../../core/theme.dart';

enum AddMode { expense, income, task }

/// The sheet that opens from the big + button: add an expense, an income or a task.
/// Returns true when something was saved, so the screens can reload.
Future<bool> showAddSheet(BuildContext context,
    {required AppStrings strings, required ApiClient api, AddMode mode = AddMode.expense}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => AddSheet(strings: strings, api: api, initialMode: mode),
  );
  return saved ?? false;
}

class AddSheet extends StatefulWidget {
  const AddSheet({super.key, required this.strings, required this.api, this.initialMode = AddMode.expense});

  final AppStrings strings;
  final ApiClient api;
  final AddMode initialMode;

  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> {
  late AddMode _mode = widget.initialMode;
  List<Category> _categories = [];
  String? _loadError;

  // Money
  String _amount = '';
  String? _categoryId;
  DateTime _date = dateOnly(DateTime.now());
  final _note = TextEditingController();

  // Task
  final _title = TextEditingController();
  Priority _priority = Priority.medium;
  DateTime? _dueDate;
  String? _dueTime; // "12:20"

  String? _error;
  bool _saving = false;

  MoneyType get _type => _mode == AddMode.income ? MoneyType.income : MoneyType.expense;
  List<Category> get _choices => _categories.where((c) => c.type == _type).toList();

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _note.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await widget.api.listCategories();
      if (mounted) setState(() => _categories = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = widget.strings.apiError(e));
    }
  }

  void _setMode(AddMode mode) {
    setState(() {
      _mode = mode;
      _error = null;
      if (!_choices.any((c) => c.id == _categoryId)) _categoryId = null;
    });
  }

  /// One tap on the number pad.
  void _press(String key) {
    setState(() {
      _error = null;
      if (key == 'back') {
        if (_amount.isNotEmpty) _amount = _amount.substring(0, _amount.length - 1);
        return;
      }
      if (key == '.' && (_amount.contains('.') || _amount.isEmpty)) return;
      final dot = _amount.indexOf('.');
      if (dot >= 0 && _amount.length - dot > 2) return; // at most 2 digits after the dot
      if (dot < 0 && key != '.' && _amount.length >= 10) return;
      if (_amount == '0' && key != '.') _amount = '';
      _amount += key;
    });
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(DateTime.now().year + 5, 12, 31),
      );

  Future<void> _save() async {
    final s = widget.strings;
    if (_mode == AddMode.task) {
      final title = _title.text.trim();
      if (title.isEmpty) return setState(() => _error = s.titleRequired);
      await _run(() => widget.api.createTask(title: title, priority: _priority, dueDate: _dueDate, dueTime: _dueTime));
      return;
    }
    final amount = parseAmount(_amount);
    if (amount == null) return setState(() => _error = s.amountInvalid);
    if (_categoryId == null) return setState(() => _error = s.categoryRequired);
    final note = _note.text.trim();
    await _run(() => widget.api.createMoney(
        type: _type, amount: amount, categoryId: _categoryId!, date: _date, note: note.isEmpty ? null : note));
  }

  Future<void> _run(Future<Object?> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = widget.strings.apiError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final c = context.nb;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + keyboard),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<AddMode>(
            key: const Key('add-mode'),
            segments: [
              ButtonSegment(value: AddMode.expense, label: Text(s.expense, key: const Key('mode-expense'))),
              ButtonSegment(value: AddMode.income, label: Text(s.income, key: const Key('mode-income'))),
              ButtonSegment(value: AddMode.task, label: Text(s.task, key: const Key('mode-task'))),
            ],
            selected: {_mode},
            showSelectedIcon: false,
            onSelectionChanged: (v) => _setMode(v.first),
          ),
          const SizedBox(height: 20),
          if (_mode == AddMode.task) ..._taskFields(s, c) else ..._moneyFields(s, c),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!,
                  key: const Key('add-error'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.coral, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('save-new'),
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            child: _saving
                ? SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.onAccent))
                : Text(s.save, style: const TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }

  List<Widget> _moneyFields(AppStrings s, DayBookColors c) {
    final shown = _amount.isEmpty ? '0' : _amount;
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('৳ ', style: TextStyle(fontSize: 30, color: c.muted, fontWeight: FontWeight.w500)),
          Text(
            s.isBengali ? toBengaliDigits(shown) : shown,
            key: const Key('add-amount'),
            style: TextStyle(
                fontSize: 52,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
                color: _amount.isEmpty ? c.stone : c.ink),
          ),
        ],
      ),
      Text(s.typeAmountHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.muted)),
      const SizedBox(height: 18),
      SectionLabel(s.category),
      if (_loadError != null)
        Text(_loadError!, style: TextStyle(color: c.coral))
      else if (_categories.isEmpty)
        const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in _choices)
              _CategoryChip(
                key: Key('cat-${cat.nameEn}'),
                category: cat,
                bengali: s.isBengali,
                selected: cat.id == _categoryId,
                onTap: () => setState(() {
                  _categoryId = cat.id;
                  _error = null;
                }),
              ),
          ],
        ),
      const SizedBox(height: 14),
      Card(
        child: Column(children: [
          _RowButton(
            key: const Key('add-date'),
            label: s.date,
            value: friendlyDate(_date, s),
            onTap: () async {
              final d = await _pick(_date);
              if (d != null) setState(() => _date = d);
            },
          ),
          const Divider(indent: 16, endIndent: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Text(s.note, style: const TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  key: const Key('add-note'),
                  controller: _note,
                  maxLength: 500,
                  textAlign: TextAlign.end,
                  decoration: InputDecoration(
                    hintText: s.addANote,
                    counterText: '',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      _NumberPad(onPress: _press),
    ];
  }

  List<Widget> _taskFields(AppStrings s, DayBookColors c) {
    return [
      TextField(
        key: const Key('task-title'),
        controller: _title,
        autofocus: true,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        decoration: InputDecoration(hintText: s.taskTitle, counterText: ''),
        onChanged: (_) => setState(() => _error = null),
      ),
      const SizedBox(height: 16),
      SectionLabel(s.priority),
      Wrap(spacing: 8, children: [
        for (final p in Priority.values)
          ChoiceChip(
            key: Key('priority-${p.name}'),
            avatar: Icon(Icons.circle, size: 10, color: priorityColor(context, p)),
            label: Text(s.priorityName(p)),
            selected: _priority == p,
            labelStyle: TextStyle(color: _priority == p ? c.onAccent : c.ink, fontWeight: FontWeight.w600),
            onSelected: (_) => setState(() => _priority = p),
          ),
      ]),
      const SizedBox(height: 16),
      Card(
        child: _RowButton(
          key: const Key('task-date'),
          label: s.dueDate,
          icon: Icons.event_rounded,
          value: _dueDate == null ? s.noDueDate : friendlyDate(_dueDate!, s),
          onTap: () async {
            final d = await _pick(_dueDate ?? DateTime.now());
            if (d != null) setState(() => _dueDate = d);
          },
          trailing: _dueDate == null
              ? null
              : IconButton(
                  tooltip: s.removeDate,
                  icon: Icon(Icons.close_rounded, size: 18, color: c.muted),
                  onPressed: () => setState(() {
                    _dueDate = null;
                    _dueTime = null;
                  }),
                ),
        ),
      ),
      const SizedBox(height: 10),
      Card(
        child: _RowButton(
          key: const Key('task-time'),
          label: s.remindAt,
          value: _dueTime == null ? s.noReminder : friendlyTime(_dueTime!, s),
          icon: Icons.notifications_active_rounded,
          onTap: () async {
            final parts = (_dueTime ?? '09:00').split(':');
            final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])));
            if (t == null) return;
            setState(() {
              _dueTime = hhmm(t.hour, t.minute);
              _dueDate ??= dateOnly(DateTime.now());
            });
            // Ask once for on-time reminders (without it Android may ring a few minutes late).
            Reminders.instance.askForExactTime();
          },
          trailing: _dueTime == null
              ? null
              : IconButton(
                  tooltip: s.noReminder,
                  icon: Icon(Icons.close_rounded, size: 18, color: c.muted),
                  onPressed: () => setState(() => _dueTime = null),
                ),
        ),
      ),
      if (_dueTime != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(s.reminderHint, style: TextStyle(fontSize: 12, color: c.muted)),
        ),
      const SizedBox(height: 8),
      Text(s.aiTip, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.muted)),
    ];
  }
}

/// Colour of the little priority dot.
Color priorityColor(BuildContext context, Priority p) => switch (p) {
      Priority.high => context.nb.coral,
      Priority.medium => context.nb.amber,
      Priority.low => context.nb.stone,
    };

class _CategoryChip extends StatelessWidget {
  const _CategoryChip(
      {super.key, required this.category, required this.bengali, required this.selected, required this.onTap});

  final Category category;
  final bool bengali;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    final look = categoryLook(context, category.nameEn);
    return Material(
      color: selected ? c.accent : c.card,
      shape: StadiumBorder(side: BorderSide(color: selected ? c.accent : c.line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(look.icon, size: 16, color: selected ? c.onAccent : look.color),
            const SizedBox(width: 6),
            Text(category.name(bengali),
                style: TextStyle(
                    color: selected ? c.onAccent : c.ink, fontWeight: FontWeight.w500, fontSize: 13.5)),
          ]),
        ),
      ),
    );
  }
}

class _RowButton extends StatelessWidget {
  const _RowButton(
      {super.key, required this.label, required this.value, required this.onTap, this.trailing, this.icon});

  final String label;
  final String value;
  final VoidCallback onTap;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, trailing == null ? 15 : 4, trailing == null ? 16 : 4, trailing == null ? 15 : 4),
        child: Row(children: [
          if (icon != null) ...[
            Icon(icon, size: 19, color: context.nb.blue),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.nb.muted, fontSize: 13.5)),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}

class _NumberPad extends StatelessWidget {
  const _NumberPad({required this.onPress});

  final ValueChanged<String> onPress;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', 'back'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 9,
      crossAxisSpacing: 9,
      childAspectRatio: 2.3,
      children: [
        for (final k in keys)
          Material(
            color: c.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.line)),
            child: InkWell(
              key: Key('key-$k'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => onPress(k),
              child: Center(
                child: k == 'back'
                    ? Icon(Icons.backspace_outlined, color: c.ink, size: 22)
                    : Text(k, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: c.ink)),
              ),
            ),
          ),
      ],
    );
  }
}
