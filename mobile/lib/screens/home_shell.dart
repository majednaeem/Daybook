import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/auth_controller.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import 'add/add_sheet.dart';
import 'assistant/assistant_screen.dart';
import 'finance/finance_screen.dart';
import 'home_screen.dart';
import 'settings/name_dialog.dart';
import 'settings/server_dialog.dart';
import 'tasks/tasks_screen.dart';

/// The four tabs (Home, Tasks, Money, AI) and the bottom bar with the big + in the middle.
/// IndexedStack keeps each tab's state when you switch away and back.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.strings,
    required this.api,
    required this.auth,
    required this.onToggleLanguage,
  });

  final AppStrings strings;
  final ApiClient api;
  final AuthController auth;
  final VoidCallback onToggleLanguage;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const home = 0, tasks = 1, finance = 2, assistant = 3;
  int _index = home;

  /// Each tab reloads when its number changes: when you open it again,
  /// or when something was added with + or saved from the AI chat.
  final List<int> _visits = [0, 0, 0, 0];

  void _select(int i) {
    setState(() {
      if (i != _index) _visits[i]++;
      _index = i;
    });
  }

  void _refreshAll() => setState(() {
        for (var i = 0; i < _visits.length; i++) {
          _visits[i]++;
        }
      });

  Future<void> _add() async {
    final mode = _index == tasks ? AddMode.task : AddMode.expense;
    final saved = await showAddSheet(context, strings: widget.strings, api: widget.api, mode: mode);
    if (saved) {
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(widget.strings.savedOk)));
      }
    }
  }

  Future<void> _changeName() async {
    final name = await askName(context, widget.strings, widget.auth.user?.name ?? '');
    if (name == null) return;
    try {
      await widget.auth.rename(name);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.strings.apiError(e))));
      }
    }
  }

  Future<void> _changeServer() async {
    final url = await askServerAddress(context, widget.strings, widget.api.baseUrl);
    if (url != null) await widget.auth.changeServer(url);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final menu = AccountMenu(
      strings: s,
      name: widget.auth.user?.name ?? '',
      onLanguage: widget.onToggleLanguage,
      onServer: _changeServer,
      onName: _changeName,
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: [
            HomeScreen(
              strings: s,
              api: widget.api,
              userName: widget.auth.user?.name ?? '',
              refreshKey: _visits[home],
              menu: menu,
              onOpenTasks: () => _select(tasks),
              onOpenFinance: () => _select(finance),
              onAsk: () => _select(assistant),
            ),
            TasksScreen(strings: s, api: widget.api, refreshKey: _visits[tasks]),
            FinanceScreen(strings: s, api: widget.api, refreshKey: _visits[finance]),
            AssistantScreen(strings: s, api: widget.api, onSaved: _refreshAll),
          ],
        ),
      ),
      bottomNavigationBar: _BottomBar(
        index: _index,
        onSelect: _select,
        onAdd: _add,
        labels: [s.home, s.tasks, s.finance, s.ai],
        addTooltip: s.addNew,
      ),
    );
  }
}

/// The round letter at the top of Home. Opens language and server settings.
class AccountMenu extends StatelessWidget {
  const AccountMenu({
    super.key,
    required this.strings,
    required this.name,
    required this.onLanguage,
    required this.onServer,
    required this.onName,
  });

  final AppStrings strings;
  final String name;
  final VoidCallback onLanguage;
  final VoidCallback onServer;
  final VoidCallback onName;

  @override
  Widget build(BuildContext context) {
    final c = context.nb;
    final letter = name.trim().isEmpty ? 'N' : name.trim().characters.first.toUpperCase();
    return PopupMenuButton<String>(
      key: const Key('account-menu'),
      tooltip: strings.settings,
      offset: const Offset(0, 48),
      onSelected: (v) => switch (v) {
        'language' => onLanguage(),
        'name' => onName(),
        _ => onServer(),
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const Key('name-menu'),
          value: 'name',
          child: Row(children: [
            const Icon(Icons.person_outline_rounded, size: 20),
            const SizedBox(width: 12),
            Text(strings.yourName),
          ]),
        ),
        PopupMenuItem(
          key: const Key('language-toggle'),
          value: 'language',
          child: Row(children: [
            const Icon(Icons.translate_rounded, size: 20),
            const SizedBox(width: 12),
            Text(strings.switchLanguage),
          ]),
        ),
        PopupMenuItem(
          key: const Key('server-menu'),
          value: 'server',
          child: Row(children: [
            const Icon(Icons.dns_outlined, size: 20),
            const SizedBox(width: 12),
            Text(strings.serverAddress),
          ]),
        ),
      ],
      child: CircleAvatar(
        radius: 20,
        backgroundColor: c.green,
        child: Text(letter, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.onSelect,
    required this.onAdd,
    required this.labels,
    required this.addTooltip,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final List<String> labels;
  final String addTooltip;

  static const _icons = [
    (Icons.home_outlined, Icons.home_rounded),
    (Icons.check_box_outlined, Icons.check_box_rounded),
    (Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded),
    (Icons.auto_awesome_outlined, Icons.auto_awesome),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.nb;

    Widget tab(int i) {
      final on = i == index;
      return Expanded(
        child: InkResponse(
          key: Key('tab-$i'),
          onTap: () => onSelect(i),
          radius: 36,
          child: Semantics(
            selected: on,
            button: true,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                  decoration: BoxDecoration(
                    color: on ? c.blue.withValues(alpha: 0.12) : Colors.transparent,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Icon(on ? _icons[i].$2 : _icons[i].$1, color: on ? c.blue : c.muted, size: 23),
                ),
                const SizedBox(height: 3),
                Text(labels[i],
                    style: TextStyle(
                        fontSize: 11.5,
                        color: on ? c.ink : c.muted,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              tab(0),
              tab(1),
              Expanded(
                child: Center(
                  child: Tooltip(
                    message: addTooltip,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFCF4A), Color(0xFFF2A500)],
                        ),
                        boxShadow: [
                          BoxShadow(color: c.amber.withValues(alpha: 0.45), blurRadius: 14, offset: const Offset(0, 5)),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        child: InkWell(
                          key: const Key('add-button'),
                          customBorder: const CircleBorder(),
                          onTap: onAdd,
                          child: SizedBox(
                            width: 56,
                            height: 56,
                            child: Icon(Icons.add_rounded, size: 30, color: c.ink),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              tab(2),
              tab(3),
            ],
          ),
        ),
      ),
    );
  }
}
