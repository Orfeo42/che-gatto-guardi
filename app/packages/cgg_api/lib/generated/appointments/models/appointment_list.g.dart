// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentList _$AppointmentListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return AppointmentList(
    items: (json['items'] as List<dynamic>)
        .map((e) => Appointment.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: AppointmentList._read_total(json['total']),
    additionalProperties:
        AppointmentList._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentList._readExtras(
            AppointmentList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentListToJson(AppointmentList instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'total': ?AppointmentList._write_total(instance.total),
    };
