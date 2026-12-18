import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';

/// Asks for your name. Returns the trimmed name, or null if cancelled.
Future<String?> askName(BuildContext context, AppStrings s, String current) {
  return showDialog<String>(context: context, builder: (_) => _NameDialog(strings: s, current: current));
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.strings, required this.current});

  final AppStrings strings;
  final String current;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.current);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final name = _controller.text.trim();
    if (name.isEmpty) return setState(() => _error = widget.strings.nameRequired);
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.yourName),
      content: TextField(
        key: const Key('name-field'),
        controller: _controller,
        autofocus: true,
        maxLength: 100,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(errorText: _error, counterText: ''),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(key: const Key('name-save'), onPressed: _save, child: Text(s.save)),
      ],
    );
  }
}
