// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreviewInput _$AppointmentPreviewInputFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['start_at', 'service_id', 'dogs'],
    disallowNullValues: const ['start_at', 'service_id', 'dogs'],
  );
  return AppointmentPreviewInput(
    appointmentId: json['appointment_id'] as String?,
    startAt: AppointmentPreviewInput._read_startAt(json['start_at']),
    endAt: AppointmentPreviewInput._read_endAt(json['end_at']),
    serviceId: json['service_id'] as String,
    dogs: (json['dogs'] as List<dynamic>)
        .map(
          (e) => AppointmentPreviewDogInput.fromJson(e as Map<String, dynamic>),
        )
        .toList(),
    additionalProperties:
        AppointmentPreviewInput._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentPreviewInput._readExtras(
            AppointmentPreviewInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewInputToJson(
  AppointmentPreviewInput instance,
) => <String, dynamic>{
  'appointment_id': ?instance.appointmentId,
  'start_at': ?AppointmentPreviewInput._write_startAt(instance.startAt),
  'end_at': ?AppointmentPreviewInput._write_endAt(instance.endAt),
  'service_id': instance.serviceId,
  'dogs': instance.dogs.map((e) => e.toJson()).toList(),
};
