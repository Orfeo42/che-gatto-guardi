import '../../l10n/app_localizations.dart';

final _emailShape = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? validateRequired(AppLocalizations l10n, String? value, int maxLength) {
  final text = (value ?? '').trim();
  if (text.isEmpty) {
    return l10n.errorRequired;
  }
  if (text.runes.length > maxLength) {
    return l10n.errorTooLong(maxLength);
  }
  return null;
}

String? validateOptional(AppLocalizations l10n, String? value, int maxLength) {
  final text = (value ?? '').trim();
  if (text.runes.length > maxLength) {
    return l10n.errorTooLong(maxLength);
  }
  return null;
}

String? validateEmail(AppLocalizations l10n, String? value, int maxLength) {
  final text = (value ?? '').trim();
  if (text.isNotEmpty && !_emailShape.hasMatch(text)) {
    return l10n.errorEmail;
  }
  return validateOptional(l10n, value, maxLength);
}

String? blankToNull(String value) {
  final text = value.trim();
  return text.isEmpty ? null : text;
}
