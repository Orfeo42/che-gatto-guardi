// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'billable_customer.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BillableCustomer _$BillableCustomerFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'customer_id',
      'customer_name',
      'dog_names',
      'appointment_count',
      'first_service_date',
      'last_service_date',
      'total',
    ],
    disallowNullValues: const [
      'customer_id',
      'customer_name',
      'dog_names',
      'appointment_count',
      'first_service_date',
      'last_service_date',
    ],
  );
  return BillableCustomer(
    customerId: json['customer_id'] as String,
    customerName: json['customer_name'] as String,
    dogNames: (json['dog_names'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    appointmentCount: BillableCustomer._read_appointmentCount(
      json['appointment_count'],
    ),
    firstServiceDate: json['first_service_date'] as String,
    lastServiceDate: json['last_service_date'] as String,
    total: json['total'] == null
        ? null
        : BillableCustomerTotal.fromJson(json['total'] as Map<String, dynamic>),
    additionalProperties:
        BillableCustomer._extras(json, 'additionalProperties') == null
        ? const {}
        : BillableCustomer._readExtras(
            BillableCustomer._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$BillableCustomerToJson(BillableCustomer instance) =>
    <String, dynamic>{
      'customer_id': instance.customerId,
      'customer_name': instance.customerName,
      'dog_names': instance.dogNames,
      'appointment_count': ?BillableCustomer._write_appointmentCount(
        instance.appointmentCount,
      ),
      'first_service_date': instance.firstServiceDate,
      'last_service_date': instance.lastServiceDate,
      'total': instance.total?.toJson(),
    };
