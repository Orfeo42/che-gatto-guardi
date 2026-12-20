import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/form_dialog.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/validators.dart';

Future<DogInput?> showDogForm(BuildContext context, {Dog? dog}) {
  return showDialog<DogInput>(
    context: context,
    builder: (context) => _DogFormDialog(dog: dog),
  );
}

class _DogFormDialog extends StatefulWidget {
  const _DogFormDialog({required this.dog});

  final Dog? dog;

  @override
  State<_DogFormDialog> createState() => _DogFormDialogState();
}

class _DogFormDialogState extends State<_DogFormDialog> {
  late final _name = TextEditingController(text: widget.dog?.name);
  late final _breed = TextEditingController(text: widget.dog?.breed);
  late final _notes = TextEditingController(text: widget.dog?.notes);

  @override
  void dispose() {
    _name.dispose();
    _breed.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormDialog(
      title: widget.dog == null ? l10n.dogNew : l10n.dogEdit,
      onSave: () => Navigator.pop(
        context,
        DogInput(
          name: _name.text.trim(),
          breed: blankToNull(_breed.text),
          notes: blankToNull(_notes.text),
        ),
      ),
      fields: [
        TextFormField(
          controller: _name,
          decoration: InputDecoration(labelText: l10n.fieldName),
          validator: (value) => validateRequired(l10n, value, maxNameLength),
        ),
        TextFormField(
          controller: _breed,
          decoration: InputDecoration(labelText: l10n.fieldBreed),
          validator: (value) => validateOptional(l10n, value, maxNameLength),
        ),
        TextFormField(
          controller: _notes,
          maxLines: notesMaxLines,
          minLines: 1,
          decoration: InputDecoration(labelText: l10n.fieldNotes),
          validator: (value) => validateOptional(l10n, value, maxNotesLength),
        ),
      ],
    );
  }
}
