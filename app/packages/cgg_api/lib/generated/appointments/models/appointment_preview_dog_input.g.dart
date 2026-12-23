// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview_dog_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreviewDogInput _$AppointmentPreviewDogInputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['dog_id'],
    disallowNullValues: const ['dog_id', 'discount'],
  );
  return AppointmentPreviewDogInput(
    dogId: json['dog_id'] as String,
    priceOverride: json['price_override'] == null
        ? null
        : AppointmentPreviewDogInputPriceOverride.fromJson(
            json['price_override'] as Map<String, dynamic>,
          ),
    discount: json['discount'] == null
        ? null
        : Money.fromJson(json['discount'] as Map<String, dynamic>),
    additionalProperties:
        AppointmentPreviewDogInput._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentPreviewDogInput._readExtras(
            AppointmentPreviewDogInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewDogInputToJson(
  AppointmentPreviewDogInput instance,
) => <String, dynamic>{
  'dog_id': instance.dogId,
  'price_override': ?instance.priceOverride?.toJson(),
  'discount': ?instance.discount?.toJson(),
};
