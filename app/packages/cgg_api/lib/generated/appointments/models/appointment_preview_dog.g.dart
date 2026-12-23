// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview_dog.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreviewDog _$AppointmentPreviewDogFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['dog_id', 'applied', 'without_override', 'billing'],
    disallowNullValues: const ['dog_id', 'applied', 'without_override'],
  );
  return AppointmentPreviewDog(
    dogId: json['dog_id'] as String,
    applied: AppliedPrice.fromJson(json['applied'] as Map<String, dynamic>),
    withoutOverride: AppliedPrice.fromJson(
      json['without_override'] as Map<String, dynamic>,
    ),
    billing: json['billing'] == null
        ? null
        : AppointmentPreviewDogBilling.fromJson(
            json['billing'] as Map<String, dynamic>,
          ),
    additionalProperties:
        AppointmentPreviewDog._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentPreviewDog._readExtras(
            AppointmentPreviewDog._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewDogToJson(
  AppointmentPreviewDog instance,
) => <String, dynamic>{
  'dog_id': instance.dogId,
  'applied': instance.applied.toJson(),
  'without_override': instance.withoutOverride.toJson(),
  'billing': instance.billing?.toJson(),
};
