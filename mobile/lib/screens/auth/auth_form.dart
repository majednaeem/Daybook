import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// Shared frame for the sign-in and sign-up screens.
class AuthFrame extends StatelessWidget {
  const AuthFrame({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.languageButton,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? languageButton;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(actions: [?languageButton]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: Gap.xs),
                  Text(subtitle,
                      style: text.bodyMedium
                          ?.copyWith(color: Theme.of(context).colorScheme.outline)),
                  const SizedBox(height: Gap.lg),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Error line shown above the submit button.
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Text(message!,
          key: const Key('form-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error)),
    );
  }
}

/// Primary button that shows a spinner while busy.
class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.busy, required this.onPressed});

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      key: const Key('submit'),
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: busy
          ? const SizedBox(
              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(label),
    );
  }
}

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
bool looksLikeEmail(String v) => _emailPattern.hasMatch(v.trim());
