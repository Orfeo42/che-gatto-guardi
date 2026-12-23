// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DeviceInput _$DeviceInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['token', 'platform', 'locale'],
    disallowNullValues: const ['token', 'platform', 'locale'],
  );
  return DeviceInput(
    token: json['token'] as String,
    platform: DeviceInput._read_platform(json['platform']),
    locale: DeviceInput._read_locale(json['locale']),
    additionalProperties:
        DeviceInput._extras(json, 'additionalProperties') == null
        ? const {}
        : DeviceInput._readExtras(
            DeviceInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DeviceInputToJson(DeviceInput instance) =>
    <String, dynamic>{
      'token': instance.token,
      'platform': ?DeviceInput._write_platform(instance.platform),
      'locale': ?DeviceInput._write_locale(instance.locale),
    };
