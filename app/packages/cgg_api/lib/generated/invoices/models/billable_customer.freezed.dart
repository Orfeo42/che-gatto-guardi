// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'billable_customer.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BillableCustomer {


/// Create a copy of BillableCustomer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BillableCustomerCopyWith<BillableCustomer> get copyWith => _$BillableCustomerCopyWithImpl<BillableCustomer>(this as BillableCustomer, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BillableCustomer;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BillableCustomer&&(identical(other.customerId, _this.customerId) || other.customerId == _this.customerId)&&(identical(other.customerName, _this.customerName) || other.customerName == _this.customerName)&&const DeepCollectionEquality().equals(other.dogNames, _this.dogNames)&&(identical(other.appointmentCount, _this.appointmentCount) || other.appointmentCount == _this.appointmentCount)&&(identical(other.firstServiceDate, _this.firstServiceDate) || other.firstServiceDate == _this.firstServiceDate)&&(identical(other.lastServiceDate, _this.lastServiceDate) || other.lastServiceDate == _this.lastServiceDate)&&(identical(other.total, _this.total) || other.total == _this.total)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as BillableCustomer;
  return Object.hash(runtimeType,_this.customerId,_this.customerName,const DeepCollectionEquality().hash(_this.dogNames),_this.appointmentCount,_this.firstServiceDate,_this.lastServiceDate,_this.total,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as BillableCustomer;
  return 'BillableCustomer(customerId: ${_this.customerId}, customerName: ${_this.customerName}, dogNames: ${_this.dogNames}, appointmentCount: ${_this.appointmentCount}, firstServiceDate: ${_this.firstServiceDate}, lastServiceDate: ${_this.lastServiceDate}, total: ${_this.total}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $BillableCustomerCopyWith<$Res>  {
  factory $BillableCustomerCopyWith(BillableCustomer value, $Res Function(BillableCustomer) _then) = _$BillableCustomerCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "customer_id", required: true, disallowNullValue: true) String customerId,@JsonKey(name: "customer_name", required: true, disallowNullValue: true) String customerName,@JsonKey(name: "dog_names", required: true, disallowNullValue: true) List<String> dogNames,@JsonKey(name: "appointment_count", required: true, disallowNullValue: true, fromJson: BillableCustomer._read_appointmentCount, toJson: BillableCustomer._write_appointmentCount) int appointmentCount,@JsonKey(name: "first_service_date", required: true, disallowNullValue: true) String firstServiceDate,@JsonKey(name: "last_service_date", required: true, disallowNullValue: true) String lastServiceDate,@JsonKey(required: true) BillableCustomerTotal? total,@JsonKey(readValue: BillableCustomer._extras, fromJson: BillableCustomer._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$BillableCustomerTotalCopyWith<$Res>? get total;

}
/// @nodoc
class _$BillableCustomerCopyWithImpl<$Res>
    implements $BillableCustomerCopyWith<$Res> {
  _$BillableCustomerCopyWithImpl(this._self, this._then);

  final BillableCustomer _self;
  final $Res Function(BillableCustomer) _then;

/// Create a copy of BillableCustomer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? customerId = null,Object? customerName = null,Object? dogNames = null,Object? appointmentCount = null,Object? firstServiceDate = null,Object? lastServiceDate = null,Object? total = freezed,Object? additionalProperties = null,}) {
  return _then(BillableCustomer(
customerId: null == customerId ? _self.customerId : customerId // ignore: cast_nullable_to_non_nullable
as String,customerName: null == customerName ? _self.customerName : customerName // ignore: cast_nullable_to_non_nullable
as String,dogNames: null == dogNames ? _self.dogNames : dogNames // ignore: cast_nullable_to_non_nullable
as List<String>,appointmentCount: null == appointmentCount ? _self.appointmentCount : appointmentCount // ignore: cast_nullable_to_non_nullable
as int,firstServiceDate: null == firstServiceDate ? _self.firstServiceDate : firstServiceDate // ignore: cast_nullable_to_non_nullable
as String,lastServiceDate: null == lastServiceDate ? _self.lastServiceDate : lastServiceDate // ignore: cast_nullable_to_non_nullable
as String,total: freezed == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as BillableCustomerTotal?,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of BillableCustomer
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BillableCustomerTotalCopyWith<$Res>? get total {
    if (_self.total == null) {
    return null;
  }

  return $BillableCustomerTotalCopyWith<$Res>(_self.total!, (value) {
    return _then(_self.copyWith(total: value));
  });
}
}


/// Adds pattern-matching-related methods to [BillableCustomer].
extension BillableCustomerPatterns on BillableCustomer {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({required TResult orElse(),}){
final _that = this;
switch (_that) {
case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(){
final _that = this;
switch (_that) {
case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(){
final _that = this;
switch (_that) {
case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({required TResult orElse(),}) {final _that = this;
switch (_that) {
case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>() {final _that = this;
switch (_that) {
case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>() {final _that = this;
switch (_that) {
case _:
  return null;

}
}

}

// dart format on
