import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Shown on tabs that are built in later steps. It says so plainly.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, required this.message, required this.note});

  final String message;
  final String note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: Gap.sm),
            Text(note,
                style: text.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.outline),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
