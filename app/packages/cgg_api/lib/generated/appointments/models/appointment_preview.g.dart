// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreview _$AppointmentPreviewFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['dogs'],
    disallowNullValues: const ['dogs'],
  );
  return AppointmentPreview(
    dogs: (json['dogs'] as List<dynamic>)
        .map((e) => AppointmentPreviewDog.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        AppointmentPreview._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentPreview._readExtras(
            AppointmentPreview._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewToJson(AppointmentPreview instance) =>
    <String, dynamic>{'dogs': instance.dogs.map((e) => e.toJson()).toList()};
