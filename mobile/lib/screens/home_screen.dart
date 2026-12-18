import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/strings.dart';
import '../core/theme.dart';

/// Dashboard. For now it greets the user and shows whether the backend is reachable.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.strings,
    required this.api,
    required this.userName,
  });

  final AppStrings strings;
  final ApiClient api;
  final String userName;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ServerStatus _status = ServerStatus.checking;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() => _status = ServerStatus.checking);
    final status = await widget.api.checkHealth();
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (_status) {
      ServerStatus.checking => (s.serverChecking, scheme.outline),
      ServerStatus.online => (s.serverOnline, Colors.green.shade600),
      ServerStatus.offline => (s.serverOffline, scheme.error),
    };

    return ListView(
      padding: const EdgeInsets.all(Gap.md),
      children: [
        Text(s.hello(widget.userName),
            key: const Key('greeting'),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: Gap.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Text(label,
                      key: const Key('server-status'),
                      style: Theme.of(context).textTheme.bodyLarge),
                ),
                if (_status == ServerStatus.offline)
                  TextButton(onPressed: _check, child: Text(s.retry)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
