// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview_billing.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreviewBilling _$AppointmentPreviewBillingFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['qty', 'gross', 'total'],
    disallowNullValues: const ['gross'],
  );
  return AppointmentPreviewBilling(
    qty: AppointmentPreviewBilling._read_qty(json['qty']),
    gross: Money.fromJson(json['gross'] as Map<String, dynamic>),
    total: json['total'] == null
        ? null
        : AppointmentPreviewDogBillingTotal.fromJson(
            json['total'] as Map<String, dynamic>,
          ),
    additionalProperties:
        AppointmentPreviewBilling._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentPreviewBilling._readExtras(
            AppointmentPreviewBilling._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewBillingToJson(
  AppointmentPreviewBilling instance,
) => <String, dynamic>{
  'qty': AppointmentPreviewBilling._write_qty(instance.qty),
  'gross': instance.gross.toJson(),
  'total': instance.total?.toJson(),
};
