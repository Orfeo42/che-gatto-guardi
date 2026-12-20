// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerList _$CustomerListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return CustomerList(
    items: (json['items'] as List<dynamic>)
        .map((e) => Customer.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: CustomerList._read_total(json['total']),
    additionalProperties:
        CustomerList._extras(json, 'additionalProperties') == null
        ? const {}
        : CustomerList._readExtras(
            CustomerList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CustomerListToJson(CustomerList instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'total': ?CustomerList._write_total(instance.total),
    };
