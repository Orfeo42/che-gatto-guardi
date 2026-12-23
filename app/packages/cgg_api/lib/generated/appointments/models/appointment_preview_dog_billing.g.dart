// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview_dog_billing.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreviewDogBilling _$AppointmentPreviewDogBillingFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['qty', 'gross', 'total'],
    disallowNullValues: const ['gross'],
  );
  return AppointmentPreviewDogBilling(
    qty: AppointmentPreviewDogBilling._read_qty(json['qty']),
    gross: Money.fromJson(json['gross'] as Map<String, dynamic>),
    total: json['total'] == null
        ? null
        : AppointmentPreviewDogBillingTotal.fromJson(
            json['total'] as Map<String, dynamic>,
          ),
    additionalProperties:
        AppointmentPreviewDogBilling._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : AppointmentPreviewDogBilling._readExtras(
            AppointmentPreviewDogBilling._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewDogBillingToJson(
  AppointmentPreviewDogBilling instance,
) => <String, dynamic>{
  'qty': AppointmentPreviewDogBilling._write_qty(instance.qty),
  'gross': instance.gross.toJson(),
  'total': instance.total?.toJson(),
};
