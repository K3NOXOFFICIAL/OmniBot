import 'package:flutter/material.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/settings_ui.dart';

/// A labelled text field with a character counter. Text over the limit stays
/// visible and is marked, so a long paste is never cut silently.
class PersonalizationTextField extends StatefulWidget {
  const PersonalizationTextField({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.maxChars,
    required this.onChanged,
    this.multiline = true,
  });

  final String label;
  final String hint;
  final String value;
  final int maxChars;
  final ValueChanged<String> onChanged;
  final bool multiline;

  @override
  State<PersonalizationTextField> createState() =>
      _PersonalizationTextFieldState();
}

class _PersonalizationTextFieldState extends State<PersonalizationTextField> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(PersonalizationTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    // The native limit counts UTF-16 units of the trimmed text.
    final count = widget.value.trim().length;
    final tooLong = count > widget.maxChars;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                style: TextStyle(fontSize: 13.5, color: palette.textPrimary),
              ),
            ),
            Text(
              '$count/${widget.maxChars}',
              style: TextStyle(
                fontSize: 12,
                color: tooLong
                    ? Theme.of(context).colorScheme.error
                    : palette.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _controller,
          onChanged: widget.onChanged,
          minLines: widget.multiline ? 3 : 1,
          maxLines: widget.multiline ? 10 : 1,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: palette.textPrimary,
          ),
          decoration: omniSettingsInputDecoration(
            context,
            hintText: widget.hint,
            errorText: tooLong ? context.l10n.personalizationTooLong : null,
          ),
        ),
      ],
    );
  }
}
