import 'package:material_ui/material_ui.dart';

import 'core/api_client.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'screens/home_shell.dart';

/// Root widget: themes, language and the bottom-navigation shell.
class NbotApp extends StatefulWidget {
  const NbotApp({super.key, this.apiClient});

  /// Injected in tests; the real client is created otherwise.
  final ApiClient? apiClient;

  @override
  State<NbotApp> createState() => _NbotAppState();
}

class _NbotAppState extends State<NbotApp> {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  AppLanguage _language = AppLanguage.english;

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  void _toggleLanguage() {
    setState(() {
      _language = _language == AppLanguage.english
          ? AppLanguage.bengali
          : AppLanguage.english;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(_language);
    return MaterialApp(
      title: 'Nbot AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: HomeShell(
        strings: strings,
        api: _api,
        onToggleLanguage: _toggleLanguage,
      ),
    );
  }
}
