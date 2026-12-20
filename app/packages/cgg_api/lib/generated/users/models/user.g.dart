// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

User _$UserFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'id',
      'oidc_subject',
      'name',
      'email',
      'role',
      'calendar_id',
    ],
    disallowNullValues: const ['id', 'oidc_subject', 'name', 'email', 'role'],
  );
  return User(
    id: json['id'] as String,
    oidcSubject: json['oidc_subject'] as String,
    name: json['name'] as String,
    email: json['email'] as String,
    role: User._read_role(json['role']),
    calendarId: json['calendar_id'] as String?,
    additionalProperties: User._extras(json, 'additionalProperties') == null
        ? const {}
        : User._readExtras(User._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$UserToJson(User instance) => <String, dynamic>{
  'id': instance.id,
  'oidc_subject': instance.oidcSubject,
  'name': instance.name,
  'email': instance.email,
  'role': ?User._write_role(instance.role),
  'calendar_id': instance.calendarId,
};
