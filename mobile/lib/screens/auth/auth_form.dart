import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// Frame for the first-time setup screen.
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
    final c = context.nb;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(actions: [?languageButton]),
      body: GlowBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The DayBook mark on a light tile, then the name: "Day" in white, "Book" in lime.
                    Center(
                      child: Container(
                        width: 96,
                        height: 96,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.ink,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.25), blurRadius: 40)],
                        ),
                        child: Image.asset('assets/branding/daybook_mark.png', fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(height: Gap.md),
                    Semantics(
                      label: title,
                      excludeSemantics: true,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'Day'),
                            TextSpan(
                              text: 'Book',
                              style: TextStyle(color: c.accent, fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w600, height: 1.1),
                      ),
                    ),
                    const SizedBox(height: Gap.sm),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.outline),
                    ),
                    const SizedBox(height: Gap.lg),
                    ...children,
                  ],
                ),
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
      child: Text(
        message!,
        key: const Key('form-error'),
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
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
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(label),
    );
  }
}
