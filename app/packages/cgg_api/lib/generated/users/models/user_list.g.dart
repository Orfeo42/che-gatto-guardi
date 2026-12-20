// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UserList _$UserListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return UserList(
    items: (json['items'] as List<dynamic>)
        .map((e) => User.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: UserList._read_total(json['total']),
    additionalProperties: UserList._extras(json, 'additionalProperties') == null
        ? const {}
        : UserList._readExtras(UserList._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$UserListToJson(UserList instance) => <String, dynamic>{
  'items': instance.items.map((e) => e.toJson()).toList(),
  'total': ?UserList._write_total(instance.total),
};
