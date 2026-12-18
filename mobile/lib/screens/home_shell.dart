import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/auth_controller.dart';
import '../core/strings.dart';
import 'assistant/assistant_screen.dart';
import 'finance/finance_screen.dart';
import 'home_screen.dart';
import 'insights/insights_screen.dart';
import 'settings/server_dialog.dart';
import 'tasks/tasks_screen.dart';

/// Holds the five tabs and the bottom navigation bar.
/// IndexedStack keeps each tab's state when you switch away and back.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.strings,
    required this.api,
    required this.auth,
    required this.languageButton,
  });

  final AppStrings strings;
  final ApiClient api;
  final AuthController auth;
  final Widget languageButton;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Counts how often each tab was opened. Home and Insights reload when their count changes,
  /// so they show money and tasks you just added in another tab.
  final List<int> _visits = [0, 0, 0, 0, 0];

  void _select(int i) {
    setState(() {
      if (i != _index) _visits[i]++;
      _index = i;
    });
  }

  Future<void> _changeServer() async {
    final api = widget.api;
    final url = await askServerAddress(context, widget.strings, api.baseUrl);
    if (url != null) await widget.auth.changeServer(url);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final titles = [s.home, s.tasks, s.finance, s.insights, s.assistant];

    return Scaffold(
      appBar: AppBar(
        title: Text(_index == 0 ? s.appName : titles[_index]),
        actions: [
          widget.languageButton,
          PopupMenuButton<String>(
            key: const Key('account-menu'),
            onSelected: (value) {
              if (value == 'sign-out') widget.auth.signOut();
              if (value == 'server') _changeServer();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                key: const Key('server-menu'),
                value: 'server',
                child: Text(s.serverAddress),
              ),
              PopupMenuItem(
                key: const Key('sign-out'),
                value: 'sign-out',
                child: Text(s.signOut),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(
              strings: s, api: widget.api, userName: widget.auth.user?.name ?? '', refreshKey: _visits[0]),
          TasksScreen(strings: s, api: widget.api, refreshKey: _visits[1]),
          FinanceScreen(strings: s, api: widget.api, refreshKey: _visits[2]),
          InsightsScreen(strings: s, api: widget.api, refreshKey: _visits[3]),
          AssistantScreen(strings: s, api: widget.api),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: s.home),
          NavigationDestination(
              icon: const Icon(Icons.check_circle_outline),
              selectedIcon: const Icon(Icons.check_circle),
              label: s.tasks),
          NavigationDestination(
              icon: const Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: const Icon(Icons.account_balance_wallet),
              label: s.finance),
          NavigationDestination(
              icon: const Icon(Icons.insights_outlined),
              selectedIcon: const Icon(Icons.insights),
              label: s.insights),
          NavigationDestination(
              icon: const Icon(Icons.chat_bubble_outline),
              selectedIcon: const Icon(Icons.chat_bubble),
              label: s.assistant),
        ],
      ),
    );
  }
}
