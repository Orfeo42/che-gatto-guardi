import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/form_dialog.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/validators.dart';

Future<CustomerInput?> showCustomerForm(
  BuildContext context, {
  Customer? customer,
}) {
  return showDialog<CustomerInput>(
    context: context,
    builder: (context) => _CustomerFormDialog(customer: customer),
  );
}

class _CustomerFormDialog extends StatefulWidget {
  const _CustomerFormDialog({required this.customer});

  final Customer? customer;

  @override
  State<_CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends State<_CustomerFormDialog> {
  late final _name = TextEditingController(text: widget.customer?.name);
  late final _phone = TextEditingController(text: widget.customer?.phone);
  late final _email = TextEditingController(text: widget.customer?.email);
  late final _notes = TextEditingController(text: widget.customer?.notes);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormDialog(
      title: widget.customer == null ? l10n.customerNew : l10n.customerEdit,
      onSave: () => Navigator.pop(
        context,
        CustomerInput(
          name: _name.text.trim(),
          phone: blankToNull(_phone.text),
          email: blankToNull(_email.text),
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
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: l10n.fieldPhone),
          validator: (value) => validateOptional(l10n, value, maxPhoneLength),
        ),
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: l10n.fieldEmail),
          validator: (value) => validateEmail(l10n, value, maxEmailLength),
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
