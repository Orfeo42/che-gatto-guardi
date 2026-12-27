// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'billable_appointment_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BillableAppointmentList _$BillableAppointmentListFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['items'],
    disallowNullValues: const ['items'],
  );
  return BillableAppointmentList(
    items: (json['items'] as List<dynamic>)
        .map((e) => BillableAppointment.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        BillableAppointmentList._extras(json, 'additionalProperties') == null
        ? const {}
        : BillableAppointmentList._readExtras(
            BillableAppointmentList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$BillableAppointmentListToJson(
  BillableAppointmentList instance,
) => <String, dynamic>{'items': instance.items.map((e) => e.toJson()).toList()};
