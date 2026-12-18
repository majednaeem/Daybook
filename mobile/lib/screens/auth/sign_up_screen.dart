import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import 'auth_form.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, required this.auth, required this.strings});

  final AuthController auth;
  final AppStrings strings;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signUp(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        language: widget.strings.code,
      );
      // Signed in: close this screen so the app shows the tabs.
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = widget.strings.apiError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    InputDecoration field(String label) =>
        InputDecoration(labelText: label, border: const OutlineInputBorder());

    return AuthFrame(
      title: s.signUp,
      subtitle: s.tagline,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: field(s.name),
                validator: (v) => (v == null || v.trim().isEmpty) ? s.nameRequired : null,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                key: const Key('email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: field(s.email),
                validator: (v) => looksLikeEmail(v ?? '') ? null : s.emailInvalid,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                key: const Key('password'),
                controller: _password,
                obscureText: true,
                decoration: field(s.password),
                validator: (v) => (v == null || v.length < 8) ? s.passwordTooShort : null,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                key: const Key('confirm'),
                controller: _confirm,
                obscureText: true,
                decoration: field(s.confirmPassword),
                validator: (v) => v != _password.text ? s.passwordsDontMatch : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: Gap.lg),
              FormError(_error),
              SubmitButton(label: s.signUp, busy: _busy, onPressed: _submit),
              const SizedBox(height: Gap.sm),
              TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: Text(s.haveAccount),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
