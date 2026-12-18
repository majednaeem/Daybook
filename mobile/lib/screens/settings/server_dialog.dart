import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';

/// Asks for the server address. Returns the cleaned address, or null if cancelled.
Future<String?> askServerAddress(BuildContext context, AppStrings s, String current) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ServerDialog(strings: s, current: current),
  );
}

/// Turns "192.168.0.105:8000/" into "http://192.168.0.105:8000". Returns null if it can't be an address.
String? cleanServerAddress(String typed) {
  var text = typed.trim();
  while (text.endsWith('/')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.isEmpty) return null;
  if (!text.contains('://')) text = 'http://$text';
  final uri = Uri.tryParse(text);
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
    return null;
  }
  return text;
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog({required this.strings, required this.current});

  final AppStrings strings;
  final String current;

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final _controller = TextEditingController(text: widget.current);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final cleaned = cleanServerAddress(_controller.text);
    if (cleaned == null) {
      setState(() => _error = widget.strings.serverAddressInvalid);
      return;
    }
    Navigator.of(context).pop(cleaned);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.serverAddress),
      content: TextField(
        key: const Key('server-field'),
        controller: _controller,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(helperText: s.serverAddressHelp, helperMaxLines: 3, errorText: _error),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.cancel)),
        FilledButton(key: const Key('server-save'), onPressed: _save, child: Text(s.save)),
      ],
    );
  }
}
