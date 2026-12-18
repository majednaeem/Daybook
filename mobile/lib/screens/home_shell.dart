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

  Future<void> _add([AddMode? chosen]) async {
    final mode = chosen ?? (_index == tasks ? AddMode.task : AddMode.expense);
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
      body: GlowBackground(
        child: SafeArea(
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
                onAdd: _add,
              ),
              TasksScreen(strings: s, api: widget.api, refreshKey: _visits[tasks]),
              FinanceScreen(strings: s, api: widget.api, refreshKey: _visits[finance]),
              AssistantScreen(strings: s, api: widget.api, onSaved: _refreshAll),
            ],
          ),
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
          child: Row(
            children: [
              const Icon(Icons.person_outline_rounded, size: 20),
              const SizedBox(width: 12),
              Text(strings.yourName),
            ],
          ),
        ),
        PopupMenuItem(
          key: const Key('language-toggle'),
          value: 'language',
          child: Row(
            children: [
              const Icon(Icons.translate_rounded, size: 20),
              const SizedBox(width: 12),
              Text(strings.switchLanguage),
            ],
          ),
        ),
        PopupMenuItem(
          key: const Key('server-menu'),
          value: 'server',
          child: Row(
            children: [
              const Icon(Icons.dns_outlined, size: 20),
              const SizedBox(width: 12),
              Text(strings.serverAddress),
            ],
          ),
        ),
      ],
      child: CircleAvatar(
        radius: 22,
        backgroundColor: c.accent,
        child: Text(
          letter,
          style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w600, fontSize: 16),
        ),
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
    Icons.home_rounded,
    Icons.checklist_rounded,
    Icons.account_balance_wallet_rounded,
    Icons.auto_awesome,
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.nb;

    // The open tab is a white pill with its name; the others are just icons.
    Widget tab(int i) {
      final on = i == index;
      return Flexible(
        flex: on ? 6 : 3,
        child: Semantics(
          selected: on,
          button: true,
          label: labels[i],
          child: InkResponse(
            key: Key('tab-$i'),
            onTap: () => onSelect(i),
            radius: 30,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                height: 46,
                padding: EdgeInsets.symmetric(horizontal: on ? 12 : 0),
                decoration: BoxDecoration(
                  color: on ? c.ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icons[i], color: on ? c.onInk : c.muted, size: 22),
                    if (on) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: ExcludeSemantics(
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                            style: TextStyle(fontSize: 13, color: c.onInk, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: c.background,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          child: Container(
            height: 68,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xEB20231D),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: c.line),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))],
            ),
            child: Row(
              children: [
                tab(0),
                tab(1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Tooltip(
                    message: addTooltip,
                    child: Material(
                      color: c.accent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: const Key('add-button'),
                        customBorder: const CircleBorder(),
                        onTap: onAdd,
                        child: SizedBox(
                          width: 54,
                          height: 54,
                          child: Icon(Icons.add_rounded, size: 30, color: c.onAccent),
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
      ),
    );
  }
}
