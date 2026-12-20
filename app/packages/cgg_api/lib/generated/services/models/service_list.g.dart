// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ServiceList _$ServiceListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return ServiceList(
    items: (json['items'] as List<dynamic>)
        .map((e) => Service.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: ServiceList._read_total(json['total']),
    additionalProperties:
        ServiceList._extras(json, 'additionalProperties') == null
        ? const {}
        : ServiceList._readExtras(
            ServiceList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ServiceListToJson(ServiceList instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'total': ?ServiceList._write_total(instance.total),
    };
