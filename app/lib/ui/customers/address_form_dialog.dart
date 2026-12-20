import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/form_dialog.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/validators.dart';

Future<CustomerAddressInput?> showAddressForm(
  BuildContext context, {
  CustomerAddress? address,
  bool askDefault = true,
}) {
  return showDialog<CustomerAddressInput>(
    context: context,
    builder: (context) =>
        _AddressFormDialog(address: address, askDefault: askDefault),
  );
}

class _AddressFormDialog extends StatefulWidget {
  const _AddressFormDialog({required this.address, required this.askDefault});

  final CustomerAddress? address;
  final bool askDefault;

  @override
  State<_AddressFormDialog> createState() => _AddressFormDialogState();
}

class _AddressFormDialogState extends State<_AddressFormDialog> {
  late final _label = TextEditingController(text: widget.address?.label);
  late final _street = TextEditingController(text: widget.address?.street);
  late final _city = TextEditingController(text: widget.address?.city);
  late final _zip = TextEditingController(text: widget.address?.zip);
  late final _notes = TextEditingController(text: widget.address?.notes);
  late bool _isDefault = widget.address?.isDefault ?? false;

  @override
  void dispose() {
    _label.dispose();
    _street.dispose();
    _city.dispose();
    _zip.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wasDefault = widget.address?.isDefault ?? false;
    return FormDialog(
      title: widget.address == null ? l10n.addressNew : l10n.addressEdit,
      onSave: () => Navigator.pop(
        context,
        CustomerAddressInput(
          label: _label.text.trim(),
          street: _street.text.trim(),
          city: _city.text.trim(),
          zip: _zip.text.trim(),
          notes: blankToNull(_notes.text),
          isDefault: _isDefault,
        ),
      ),
      fields: [
        TextFormField(
          controller: _label,
          decoration: InputDecoration(labelText: l10n.fieldLabel),
          validator: (value) => validateRequired(l10n, value, maxNameLength),
        ),
        TextFormField(
          controller: _street,
          decoration: InputDecoration(labelText: l10n.fieldStreet),
          validator: (value) => validateRequired(l10n, value, maxNameLength),
        ),
        TextFormField(
          controller: _city,
          decoration: InputDecoration(labelText: l10n.fieldCity),
          validator: (value) => validateRequired(l10n, value, maxNameLength),
        ),
        TextFormField(
          controller: _zip,
          decoration: InputDecoration(labelText: l10n.fieldZip),
          validator: (value) => validateRequired(l10n, value, maxZipLength),
        ),
        TextFormField(
          controller: _notes,
          maxLines: notesMaxLines,
          minLines: 1,
          decoration: InputDecoration(labelText: l10n.fieldNotes),
          validator: (value) => validateOptional(l10n, value, maxNotesLength),
        ),
        if (widget.askDefault)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.makeDefault),
            value: _isDefault,
            onChanged: wasDefault
                ? null
                : (value) => setState(() => _isDefault = value),
          ),
      ],
    );
  }
}
