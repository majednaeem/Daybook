import 'package:material_ui/material_ui.dart';

import 'core/api_client.dart';
import 'core/auth_controller.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'core/token_store.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/home_shell.dart';
import 'screens/settings/server_dialog.dart';

/// Root widget: themes, language, and which screen to show for the sign-in state.
class NbotApp extends StatefulWidget {
  const NbotApp({super.key, this.apiClient, this.tokenStore});

  /// Injected in tests; real ones are created otherwise.
  final ApiClient? apiClient;
  final TokenStore? tokenStore;

  @override
  State<NbotApp> createState() => _NbotAppState();
}

class _NbotAppState extends State<NbotApp> {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  late final AuthController _auth =
      AuthController(api: _api, tokenStore: widget.tokenStore ?? SecureTokenStore());
  AppLanguage _language = AppLanguage.english;
  String? _languageSyncedFor;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    _auth.restore();
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _auth.dispose();
    _api.close();
    super.dispose();
  }

  /// After sign-in, switch to the language saved in the user's profile (once per user).
  void _onAuthChanged() {
    final user = _auth.user;
    if (_auth.status == AuthStatus.signedIn && user != null && _languageSyncedFor != user.id) {
      _languageSyncedFor = user.id;
      _language = user.language == 'bn' ? AppLanguage.bengali : AppLanguage.english;
    }
    if (_auth.status == AuthStatus.signedOut) _languageSyncedFor = null;
    setState(() {});
  }

  void _toggleLanguage() {
    setState(() {
      _language =
          _language == AppLanguage.english ? AppLanguage.bengali : AppLanguage.english;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(_language);
    final languageButton = TextButton(
      key: const Key('language-toggle'),
      onPressed: _toggleLanguage,
      child: Text(strings.switchLanguage),
    );

    final Widget home = switch (_auth.status) {
      AuthStatus.loading => const Scaffold(body: Center(child: CircularProgressIndicator())),
      AuthStatus.unreachable => _UnreachableScreen(strings: strings, auth: _auth),
      AuthStatus.signedOut => SignInScreen(
          auth: _auth, strings: strings, languageButton: languageButton),
      AuthStatus.signedIn => HomeShell(
          strings: strings,
          api: _api,
          auth: _auth,
          languageButton: languageButton,
        ),
    };

    return MaterialApp(
      title: 'Nbot AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: home,
    );
  }
}

/// Shown when a saved sign-in exists but the server can't be reached.
class _UnreachableScreen extends StatelessWidget {
  const _UnreachableScreen({required this.strings, required this.auth});

  final AppStrings strings;
  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(strings.serverOffline,
                  style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: Gap.md),
              Text(auth.api.baseUrl, key: const Key('server-url'), textAlign: TextAlign.center),
              const SizedBox(height: Gap.md),
              FilledButton(onPressed: auth.restore, child: Text(strings.retry)),
              const SizedBox(height: Gap.sm),
              TextButton(
                key: const Key('change-server'),
                onPressed: () async {
                  final url = await askServerAddress(context, strings, auth.api.baseUrl);
                  if (url != null) await auth.changeServer(url);
                },
                child: Text(strings.changeServer),
              ),
              TextButton(onPressed: auth.signOut, child: Text(strings.signOut)),
            ],
          ),
        ),
      ),
    );
  }
}
