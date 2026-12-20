// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentInput _$AppointmentInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['start_at', 'end_at', 'service_id', 'user_id', 'dogs'],
    disallowNullValues: const [
      'start_at',
      'end_at',
      'service_id',
      'user_id',
      'dogs',
    ],
  );
  return AppointmentInput(
    startAt: AppointmentInput._read_startAt(json['start_at']),
    endAt: AppointmentInput._read_endAt(json['end_at']),
    serviceId: json['service_id'] as String,
    userId: json['user_id'] as String,
    dogs: (json['dogs'] as List<dynamic>)
        .map((e) => AppointmentDogInput.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        AppointmentInput._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentInput._readExtras(
            AppointmentInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentInputToJson(AppointmentInput instance) =>
    <String, dynamic>{
      'start_at': ?AppointmentInput._write_startAt(instance.startAt),
      'end_at': ?AppointmentInput._write_endAt(instance.endAt),
      'service_id': instance.serviceId,
      'user_id': instance.userId,
      'dogs': instance.dogs.map((e) => e.toJson()).toList(),
    };
