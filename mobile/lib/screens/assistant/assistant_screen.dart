import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/category_look.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// Chat with DayBook AI. Suggestions (new expense, new task) appear as cards;
/// they are saved only when the user taps Save.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key, required this.strings, required this.api, this.onSaved});

  final AppStrings strings;
  final ApiClient api;

  /// Called after a suggestion is saved, so other tabs can reload.
  final VoidCallback? onSaved;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatItem> _items = [];
  bool _sending = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final history = await widget.api.chatHistory();
      if (!mounted) return;
      setState(() => _items
        ..clear()
        ..addAll(history));
      _toBottom();
    } on ApiException {
      // Empty chat is fine; sending will show the real error.
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    final message = _input.text.trim();
    if (message.isEmpty || _sending) return;
    setState(() {
      _items.add(ChatItem(fromUser: true, text: message));
      _sending = true;
      _input.clear();
    });
    _toBottom();
    try {
      final reply = await widget.api.chat(message);
      if (!mounted) return;
      setState(() => _items.add(ChatItem(fromUser: false, text: reply.text, proposals: reply.proposals)));
    } on ApiException catch (e) {
      if (!mounted) return;
      // Put the text back so the user can try again.
      setState(() {
        _items.removeLast();
        _input.text = message;
      });
      _toast(widget.strings.apiError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
      _toBottom();
    }
  }

  Future<void> _save(Proposal p) async {
    setState(() => p.state = ProposalState.saving);
    final d = p.data;
    try {
      if (p.isTransaction) {
        await widget.api.createMoney(
          type: d['type'] == 'income' ? MoneyType.income : MoneyType.expense,
          amount: d['amount'] as String,
          categoryId: d['category_id'] as String,
          date: DateTime.parse(d['date'] as String),
          note: d['note'] as String?,
        );
      } else {
        await widget.api.createTask(
          title: d['title'] as String,
          priority: Priority.values.byName(d['priority'] as String),
          dueDate: d['due_date'] == null ? null : DateTime.parse(d['due_date'] as String),
          dueTime: d['due_time'] as String?,
        );
      }
      if (!mounted) return;
      setState(() => p.state = ProposalState.saved);
      widget.onSaved?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => p.state = ProposalState.waiting);
      _toast(widget.strings.apiError(e));
    }
  }

  Future<void> _clear() async {
    final s = widget.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.clearChatQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.delete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.api.clearChat();
      if (mounted) setState(_items.clear);
    } on ApiException catch (e) {
      if (mounted) _toast(s.apiError(e));
    }
  }

  void _ask(String text) {
    _input.text = text;
    _send();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final c = context.nb;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
          child: Row(children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: c.accent,
              child: Icon(Icons.auto_awesome, color: c.onAccent, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('DayBook AI', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text(s.assistantTagline, style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
            ),
            if (_items.isNotEmpty && !_sending)
              IconButton(
                key: const Key('clear-chat'),
                tooltip: s.clearChat,
                onPressed: _clear,
                icon: Icon(Icons.delete_outline_rounded, color: c.muted),
              ),
          ]),
        ),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            children: [
              _Bubble(fromUser: false, text: s.chatWelcome),
              if (!_loaded) const Center(child: Padding(padding: EdgeInsets.all(Gap.md), child: CircularProgressIndicator())),
              for (final item in _items) ...[
                _Bubble(fromUser: item.fromUser, text: item.text),
                for (final p in item.proposals)
                  _ProposalCard(
                    proposal: p,
                    strings: s,
                    onSave: () => _save(p),
                    onDismiss: () => setState(() => p.state = ProposalState.dismissed),
                  ),
              ],
              if (_sending)
                Padding(
                  padding: const EdgeInsets.all(Gap.sm),
                  child: Row(children: [
                    const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: Gap.sm),
                    Text(s.thinking, key: const Key('thinking'), style: TextStyle(color: c.muted)),
                  ]),
                ),
              if (_loaded && _items.isEmpty && !_sending)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final q in s.chatSuggestions)
                      ActionChip(label: Text(q, style: const TextStyle(fontSize: 12.5)), onPressed: () => _ask(q)),
                  ]),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('chat-input'),
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: s.askAi,
                    counterText: '',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(26)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26), borderSide: BorderSide(color: c.line)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26), borderSide: BorderSide(color: c.accent)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                key: const Key('chat-send'),
                tooltip: s.send,
                onPressed: _sending ? null : _send,
                style: IconButton.styleFrom(
                    backgroundColor: c.accent, foregroundColor: c.onAccent, fixedSize: const Size(50, 50)),
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.fromUser, required this.text});

  final bool fromUser;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    const r = Radius.circular(18);
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        decoration: BoxDecoration(
          color: fromUser ? c.accent : c.card,
          border: fromUser ? null : Border.all(color: c.line),
          borderRadius: BorderRadius.only(
            topLeft: r,
            topRight: r,
            bottomLeft: fromUser ? r : const Radius.circular(6),
            bottomRight: fromUser ? const Radius.circular(6) : r,
          ),
        ),
        child: SelectableText(
          text,
          style: TextStyle(
              color: fromUser ? c.onAccent : c.ink,
              fontSize: 14,
              height: 1.45,
              fontWeight: fromUser ? FontWeight.w500 : null),
        ),
      ),
    );
  }
}

/// A suggestion from DayBook AI with Save / No buttons.
class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.proposal,
    required this.strings,
    required this.onSave,
    required this.onDismiss,
  });

  final Proposal proposal;
  final AppStrings strings;
  final VoidCallback onSave;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final d = proposal.data;
    final text = Theme.of(context).textTheme;

    final String title;
    final List<String> lines;
    if (proposal.isTransaction) {
      final isIncome = d['type'] == 'income';
      title = '${isIncome ? s.income : s.expense}: ${formatMoney(d['amount'] as String, s)}';
      lines = [
        '${s.category}: ${s.isBengali ? d['category_bn'] : d['category_en']}',
        '${s.date}: ${friendlyDate(DateTime.parse(d['date'] as String), s)}',
        if (d['note'] != null) d['note'] as String,
      ];
    } else {
      title = '${s.newTask}: ${d['title']}';
      lines = [
        '${s.priority}: ${s.priorityName(Priority.values.byName(d['priority'] as String))}',
        '${s.dueDate}: ${d['due_date'] == null ? s.noDueDate : friendlyDate(DateTime.parse(d['due_date'] as String), s)}',
        if (d['due_time'] != null) '${s.remindAt}: ${friendlyTime(d['due_time'] as String, s)}',
      ];
    }

    final c = context.nb;
    final look = proposal.isTransaction
        ? categoryLook(context, d['category_en'] as String? ?? '')
        : (icon: Icons.check_box_rounded, color: c.green, background: c.greenSoft);

    final Widget footer = switch (proposal.state) {
      ProposalState.saved => Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: c.greenSoft, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.check_rounded, color: c.green, size: 18),
            const SizedBox(width: Gap.xs),
            Text(s.saved,
                key: const Key('proposal-saved'),
                style: TextStyle(color: c.green, fontWeight: FontWeight.w600)),
          ]),
        ),
      ProposalState.dismissed => Text(s.dismissed, style: text.bodySmall?.copyWith(color: c.muted)),
      _ => Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const Key('proposal-save'),
                onPressed: proposal.state == ProposalState.saving ? null : onSave,
                child: Text(s.save),
              ),
            ),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: OutlinedButton(
                onPressed: proposal.state == ProposalState.saving ? null : onDismiss,
                child: Text(s.dismiss),
              ),
            ),
          ],
        ),
    };

    return Container(
      key: const Key('proposal'),
      margin: const EdgeInsets.only(bottom: 10, right: 24),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconBadge(icon: look.icon, color: look.color, background: look.background),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.suggestion, style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 2),
                Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                for (final l in lines) Text(l, style: TextStyle(fontSize: 12.5, color: c.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          footer,
        ],
      ),
    );
  }
}
