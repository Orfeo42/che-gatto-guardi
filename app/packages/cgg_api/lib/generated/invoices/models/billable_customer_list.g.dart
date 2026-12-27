// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'billable_customer_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BillableCustomerList _$BillableCustomerListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items'],
    disallowNullValues: const ['items'],
  );
  return BillableCustomerList(
    items: (json['items'] as List<dynamic>)
        .map((e) => BillableCustomer.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        BillableCustomerList._extras(json, 'additionalProperties') == null
        ? const {}
        : BillableCustomerList._readExtras(
            BillableCustomerList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$BillableCustomerListToJson(
  BillableCustomerList instance,
) => <String, dynamic>{'items': instance.items.map((e) => e.toJson()).toList()};
