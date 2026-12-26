// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Settings _$SettingsFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['default_currency'],
    disallowNullValues: const ['default_currency', 'push'],
  );
  return Settings(
    defaultCurrency: json['default_currency'] as String,
    push: json['push'] == null
        ? null
        : PushSettings.fromJson(json['push'] as Map<String, dynamic>),
    additionalProperties: Settings._extras(json, 'additionalProperties') == null
        ? const {}
        : Settings._readExtras(Settings._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$SettingsToJson(Settings instance) => <String, dynamic>{
  'default_currency': instance.defaultCurrency,
  'push': ?instance.push?.toJson(),
};
