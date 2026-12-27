// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'billable_appointment.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BillableAppointment _$BillableAppointmentFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'appointment_id',
      'start_at',
      'end_at',
      'service_date',
      'service_name',
      'dog_names',
      'amount',
    ],
    disallowNullValues: const [
      'appointment_id',
      'start_at',
      'end_at',
      'service_date',
      'service_name',
      'dog_names',
      'amount',
    ],
  );
  return BillableAppointment(
    appointmentId: json['appointment_id'] as String,
    startAt: BillableAppointment._read_startAt(json['start_at']),
    endAt: BillableAppointment._read_endAt(json['end_at']),
    serviceDate: json['service_date'] as String,
    serviceName: json['service_name'] as String,
    dogNames: (json['dog_names'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    amount: Money.fromJson(json['amount'] as Map<String, dynamic>),
    additionalProperties:
        BillableAppointment._extras(json, 'additionalProperties') == null
        ? const {}
        : BillableAppointment._readExtras(
            BillableAppointment._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$BillableAppointmentToJson(
  BillableAppointment instance,
) => <String, dynamic>{
  'appointment_id': instance.appointmentId,
  'start_at': ?BillableAppointment._write_startAt(instance.startAt),
  'end_at': ?BillableAppointment._write_endAt(instance.endAt),
  'service_date': instance.serviceDate,
  'service_name': instance.serviceName,
  'dog_names': instance.dogNames,
  'amount': instance.amount.toJson(),
};
