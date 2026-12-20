import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'layout.dart';

class FormDialog extends StatefulWidget {
  const FormDialog({
    super.key,
    required this.title,
    required this.fields,
    required this.onSave,
    this.canSave = true,
  });

  final String title;
  final List<Widget> fields;
  final VoidCallback onSave;
  final bool canSave;

  @override
  State<FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<FormDialog> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final field in widget.fields) ...[
                field,
                const SizedBox(height: dialogFieldGap),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: widget.canSave
              ? () {
                  if (_formKey.currentState!.validate()) {
                    widget.onSave();
                  }
                }
              : null,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
