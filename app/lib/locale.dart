import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/widgets.dart';

const italianLocale = Locale('it');
const englishLocale = Locale('en');

/// The first locale is the default one.
const appLocales = [italianLocale, englishLocale];

Locale resolveLocale(List<Locale> preferred) =>
    basicLocaleListResolution(preferred, appLocales);

DeviceLocale resolveDeviceLocale(List<Locale> preferred) =>
    resolveLocale(preferred) == englishLocale
    ? DeviceLocale.en
    : DeviceLocale.it;
