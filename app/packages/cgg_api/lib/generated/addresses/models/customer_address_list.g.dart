// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_address_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerAddressList _$CustomerAddressListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return CustomerAddressList(
    items: (json['items'] as List<dynamic>)
        .map((e) => CustomerAddress.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: CustomerAddressList._read_total(json['total']),
    additionalProperties:
        CustomerAddressList._extras(json, 'additionalProperties') == null
        ? const {}
        : CustomerAddressList._readExtras(
            CustomerAddressList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CustomerAddressListToJson(
  CustomerAddressList instance,
) => <String, dynamic>{
  'items': instance.items.map((e) => e.toJson()).toList(),
  'total': ?CustomerAddressList._write_total(instance.total),
};
