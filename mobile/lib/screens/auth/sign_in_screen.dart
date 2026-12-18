import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../settings/server_dialog.dart';
import 'auth_form.dart';
import 'sign_up_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.auth,
    required this.strings,
    required this.languageButton,
  });

  final AuthController auth;
  final AppStrings strings;
  final Widget languageButton;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signIn(email: _email.text, password: _password.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = widget.strings.apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeServer() async {
    final url = await askServerAddress(context, widget.strings, widget.auth.api.baseUrl);
    if (url != null) {
      setState(() => _error = null);
      await widget.auth.changeServer(url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AuthFrame(
      title: s.appName,
      subtitle: s.tagline,
      languageButton: widget.languageButton,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(labelText: s.email, border: const OutlineInputBorder()),
                validator: (v) => looksLikeEmail(v ?? '') ? null : s.emailInvalid,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                key: const Key('password'),
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration:
                    InputDecoration(labelText: s.password, border: const OutlineInputBorder()),
                validator: (v) => (v == null || v.isEmpty) ? s.passwordRequired : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: Gap.lg),
              FormError(_error),
              SubmitButton(label: s.signIn, busy: _busy, onPressed: _submit),
              const SizedBox(height: Gap.sm),
              TextButton(
                key: const Key('go-sign-up'),
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => SignUpScreen(auth: widget.auth, strings: s),
                        )),
                child: Text(s.noAccount),
              ),
              const SizedBox(height: Gap.md),
              TextButton.icon(
                key: const Key('change-server'),
                icon: const Icon(Icons.dns_outlined, size: 18),
                label: Text('${s.serverAddress}: ${widget.auth.api.baseUrl}',
                    overflow: TextOverflow.ellipsis),
                onPressed: _busy ? null : _changeServer,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
