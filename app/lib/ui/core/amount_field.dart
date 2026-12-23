import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'money.dart';

const int _helperMaxLines = 3;

class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.label,
    this.unit,
    this.hint,
    this.helper,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.required = false,
  });

  final String label;
  final String? unit;
  final String? hint;
  final String? helper;
  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      onChanged: onChanged,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: hint,
        hintStyle: TextStyle(
          color: theme.colorScheme.outline,
          fontStyle: FontStyle.italic,
        ),
        suffixText: unit,
        suffixStyle: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
        helperText: helper,
        helperMaxLines: _helperMaxLines,
      ),
      validator: (value) {
        final text = (value ?? '').trim();
        if (text.isEmpty && !required) {
          return null;
        }
        return parseAmountMinor(text) == null ? l10n.errorAmount : null;
      },
    );
  }
}
