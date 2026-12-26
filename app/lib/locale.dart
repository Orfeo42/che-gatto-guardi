import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/widgets.dart';

import 'l10n/app_localizations.dart';

const italianLocale = Locale('it');
const englishLocale = Locale('en');

/// The first locale is the default one.
const appLocales = [italianLocale, englishLocale];

Locale resolveLocale(List<Locale> preferred) =>
    basicLocaleListResolution(preferred, appLocales);

/// The texts used outside the widgets, such as in the notifications.
AppLocalizations resolveLocalizations(List<Locale> preferred) =>
    lookupAppLocalizations(resolveLocale(preferred));

DeviceLocale resolveDeviceLocale(List<Locale> preferred) =>
    resolveLocale(preferred) == englishLocale
    ? DeviceLocale.en
    : DeviceLocale.it;
