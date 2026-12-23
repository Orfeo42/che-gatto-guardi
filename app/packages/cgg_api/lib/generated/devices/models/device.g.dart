// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Device _$DeviceFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['id', 'platform', 'locale'],
    disallowNullValues: const ['id', 'platform', 'locale'],
  );
  return Device(
    id: json['id'] as String,
    platform: Device._read_platform(json['platform']),
    locale: Device._read_locale(json['locale']),
    additionalProperties: Device._extras(json, 'additionalProperties') == null
        ? const {}
        : Device._readExtras(Device._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$DeviceToJson(Device instance) => <String, dynamic>{
  'id': instance.id,
  'platform': ?Device._write_platform(instance.platform),
  'locale': ?Device._write_locale(instance.locale),
};
