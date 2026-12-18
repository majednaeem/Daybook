import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../settings/server_dialog.dart';
import 'auth_form.dart';

/// Shown only on the very first launch: enter the access key once.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.auth, required this.strings, required this.languageButton});

  final AuthController auth;
  final AppStrings strings;
  final Widget languageButton;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _form = GlobalKey<FormState>();
  final _key = TextEditingController();
  final _name = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.setUp(key: _key.text, name: _name.text.trim(), language: widget.strings.code);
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
        Text(s.setupIntro, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: Gap.lg),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('owner-key'),
                controller: _key,
                obscureText: _hidden,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: s.accessKey,
                  helperText: s.accessKeyHelp,
                  helperMaxLines: 2,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: s.showKey,
                    icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? s.accessKeyRequired : null,
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                key: const Key('owner-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.yourNameOptional, border: const OutlineInputBorder()),
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: Gap.lg),
              FormError(_error),
              SubmitButton(label: s.start, busy: _busy, onPressed: _submit),
              const SizedBox(height: Gap.md),
              TextButton.icon(
                key: const Key('change-server'),
                icon: const Icon(Icons.dns_outlined, size: 18),
                label: Text('${s.serverAddress}: ${widget.auth.api.baseUrl}', overflow: TextOverflow.ellipsis),
                onPressed: _busy ? null : _changeServer,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
