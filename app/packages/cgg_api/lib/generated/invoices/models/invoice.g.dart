// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Invoice _$InvoiceFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'id',
      'customer_id',
      'period_from',
      'period_to',
      'subtotal',
      'discount_reason',
      'total',
      'status',
      'created_at',
      'sent_at',
      'paid_at',
      'rows',
    ],
    disallowNullValues: const [
      'id',
      'customer_id',
      'period_from',
      'period_to',
      'subtotal',
      'discount',
      'total',
      'status',
      'created_at',
      'rows',
    ],
  );
  return Invoice(
    id: json['id'] as String,
    customerId: json['customer_id'] as String,
    periodFrom: json['period_from'] as String,
    periodTo: json['period_to'] as String,
    subtotal: Money.fromJson(json['subtotal'] as Map<String, dynamic>),
    discount: json['discount'] == null
        ? null
        : Discount.fromJson(json['discount'] as Map<String, dynamic>),
    discountReason: json['discount_reason'] as String?,
    total: Money.fromJson(json['total'] as Map<String, dynamic>),
    status: Invoice._read_status(json['status']),
    createdAt: Invoice._read_createdAt(json['created_at']),
    sentAt: Invoice._read_sentAt(json['sent_at']),
    paidAt: Invoice._read_paidAt(json['paid_at']),
    rows: (json['rows'] as List<dynamic>)
        .map((e) => InvoiceRow.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties: Invoice._extras(json, 'additionalProperties') == null
        ? const {}
        : Invoice._readExtras(Invoice._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$InvoiceToJson(Invoice instance) => <String, dynamic>{
  'id': instance.id,
  'customer_id': instance.customerId,
  'period_from': instance.periodFrom,
  'period_to': instance.periodTo,
  'subtotal': instance.subtotal.toJson(),
  'discount': ?instance.discount?.toJson(),
  'discount_reason': instance.discountReason,
  'total': instance.total.toJson(),
  'status': ?Invoice._write_status(instance.status),
  'created_at': ?Invoice._write_createdAt(instance.createdAt),
  'sent_at': Invoice._write_sentAt(instance.sentAt),
  'paid_at': Invoice._write_paidAt(instance.paidAt),
  'rows': instance.rows.map((e) => e.toJson()).toList(),
};
