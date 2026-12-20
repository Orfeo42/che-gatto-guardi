// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice_row.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvoiceRow _$InvoiceRowFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'id',
      'appointment_id',
      'dog_id',
      'service_date',
      'service_name',
      'pricing',
      'qty',
      'unit_price',
      'price_source',
      'discount',
      'amount',
    ],
    disallowNullValues: const [
      'id',
      'appointment_id',
      'dog_id',
      'service_date',
      'service_name',
      'pricing',
      'unit_price',
      'price_source',
      'amount',
    ],
  );
  return InvoiceRow(
    id: json['id'] as String,
    appointmentId: json['appointment_id'] as String,
    dogId: json['dog_id'] as String,
    serviceDate: json['service_date'] as String,
    serviceName: json['service_name'] as String,
    pricing: InvoiceRow._read_pricing(json['pricing']),
    qty: InvoiceRow._read_qty(json['qty']),
    unitPrice: Money.fromJson(json['unit_price'] as Map<String, dynamic>),
    priceSource: InvoiceRow._read_priceSource(json['price_source']),
    discount: json['discount'] == null
        ? null
        : InvoiceRowDiscount.fromJson(json['discount'] as Map<String, dynamic>),
    amount: Money.fromJson(json['amount'] as Map<String, dynamic>),
    additionalProperties:
        InvoiceRow._extras(json, 'additionalProperties') == null
        ? const {}
        : InvoiceRow._readExtras(
            InvoiceRow._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$InvoiceRowToJson(InvoiceRow instance) =>
    <String, dynamic>{
      'id': instance.id,
      'appointment_id': instance.appointmentId,
      'dog_id': instance.dogId,
      'service_date': instance.serviceDate,
      'service_name': instance.serviceName,
      'pricing': ?InvoiceRow._write_pricing(instance.pricing),
      'qty': InvoiceRow._write_qty(instance.qty),
      'unit_price': instance.unitPrice.toJson(),
      'price_source': ?InvoiceRow._write_priceSource(instance.priceSource),
      'discount': instance.discount?.toJson(),
      'amount': instance.amount.toJson(),
    };
