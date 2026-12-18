import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/auth_controller.dart';
import '../core/strings.dart';
import 'home_screen.dart';
import 'finance/finance_screen.dart';
import 'placeholder_screen.dart';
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
            },
            itemBuilder: (_) => [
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
          HomeScreen(strings: s, api: widget.api, userName: widget.auth.user?.name ?? ''),
          TasksScreen(strings: s, api: widget.api),
          FinanceScreen(strings: s, api: widget.api),
          PlaceholderScreen(message: s.insightsSoon, note: s.comingSoon),
          PlaceholderScreen(message: s.assistantSoon, note: s.comingSoon),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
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
