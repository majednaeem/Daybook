import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/formatting.dart';
import '../../core/models.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';

/// Chat with Nbot. Suggestions (new expense, new task) appear as cards;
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

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(Gap.md),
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
                    Text(s.thinking, key: const Key('thinking')),
                  ]),
                ),
              if (_items.isNotEmpty && !_sending)
                Align(
                  child: TextButton.icon(
                    key: const Key('clear-chat'),
                    onPressed: _clear,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(s.clearChat),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.md, Gap.xs, Gap.sm, Gap.sm),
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
                      hintText: s.askNbot,
                      counterText: '',
                      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                      contentPadding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
                    ),
                  ),
                ),
                const SizedBox(width: Gap.xs),
                IconButton.filled(
                  key: const Key('chat-send'),
                  tooltip: s.send,
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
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
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: Gap.sm),
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        decoration: BoxDecoration(
          color: fromUser ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: SelectableText(
          text,
          style: TextStyle(color: fromUser ? scheme.onPrimary : scheme.onSurface),
        ),
      ),
    );
  }
}

/// A suggestion from Nbot with Save / No buttons.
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
      ];
    }

    final Widget footer = switch (proposal.state) {
      ProposalState.saved => Row(children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 18),
          const SizedBox(width: Gap.xs),
          Text(s.saved, key: const Key('proposal-saved')),
        ]),
      ProposalState.dismissed => Text(s.dismissed, style: text.bodySmall),
      _ => Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: proposal.state == ProposalState.saving ? null : onDismiss,
              child: Text(s.dismiss),
            ),
            const SizedBox(width: Gap.xs),
            FilledButton(
              key: const Key('proposal-save'),
              onPressed: proposal.state == ProposalState.saving ? null : onSave,
              child: Text(s.save),
            ),
          ],
        ),
    };

    return Card(
      key: const Key('proposal'),
      margin: const EdgeInsets.only(bottom: Gap.sm, right: Gap.lg),
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.suggestion, style: text.labelSmall),
            const SizedBox(height: Gap.xs),
            Text(title, style: text.titleSmall),
            for (final l in lines) Text(l),
            const SizedBox(height: Gap.sm),
            footer,
          ],
        ),
      ),
    );
  }
}
