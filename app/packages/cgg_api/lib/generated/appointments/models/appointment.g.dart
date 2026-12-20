// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Appointment _$AppointmentFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'id',
      'start_at',
      'end_at',
      'service_id',
      'user_id',
      'status',
      'done_at',
      'done_by',
      'calendar_sync_status',
      'dogs',
      'route_url',
    ],
    disallowNullValues: const [
      'id',
      'start_at',
      'end_at',
      'service_id',
      'user_id',
      'status',
      'calendar_sync_status',
      'dogs',
      'route_url',
    ],
  );
  return Appointment(
    id: json['id'] as String,
    startAt: Appointment._read_startAt(json['start_at']),
    endAt: Appointment._read_endAt(json['end_at']),
    serviceId: json['service_id'] as String,
    userId: json['user_id'] as String,
    status: Appointment._read_status(json['status']),
    doneAt: Appointment._read_doneAt(json['done_at']),
    doneBy: json['done_by'] as String?,
    calendarSyncStatus: Appointment._read_calendarSyncStatus(
      json['calendar_sync_status'],
    ),
    dogs: (json['dogs'] as List<dynamic>)
        .map((e) => AppointmentDog.fromJson(e as Map<String, dynamic>))
        .toList(),
    routeUrl: json['route_url'] as String,
    additionalProperties:
        Appointment._extras(json, 'additionalProperties') == null
        ? const {}
        : Appointment._readExtras(
            Appointment._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentToJson(Appointment instance) =>
    <String, dynamic>{
      'id': instance.id,
      'start_at': ?Appointment._write_startAt(instance.startAt),
      'end_at': ?Appointment._write_endAt(instance.endAt),
      'service_id': instance.serviceId,
      'user_id': instance.userId,
      'status': ?Appointment._write_status(instance.status),
      'done_at': Appointment._write_doneAt(instance.doneAt),
      'done_by': instance.doneBy,
      'calendar_sync_status': ?Appointment._write_calendarSyncStatus(
        instance.calendarSyncStatus,
      ),
      'dogs': instance.dogs.map((e) => e.toJson()).toList(),
      'route_url': instance.routeUrl,
    };
