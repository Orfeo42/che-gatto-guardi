// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvoiceList _$InvoiceListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return InvoiceList(
    items: (json['items'] as List<dynamic>)
        .map((e) => Invoice.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: InvoiceList._read_total(json['total']),
    additionalProperties:
        InvoiceList._extras(json, 'additionalProperties') == null
        ? const {}
        : InvoiceList._readExtras(
            InvoiceList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$InvoiceListToJson(InvoiceList instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'total': ?InvoiceList._write_total(instance.total),
    };
