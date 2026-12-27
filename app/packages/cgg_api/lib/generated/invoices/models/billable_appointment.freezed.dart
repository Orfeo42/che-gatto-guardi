// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'billable_appointment.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BillableAppointment {


/// Create a copy of BillableAppointment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BillableAppointmentCopyWith<BillableAppointment> get copyWith => _$BillableAppointmentCopyWithImpl<BillableAppointment>(this as BillableAppointment, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BillableAppointment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BillableAppointment&&(identical(other.appointmentId, _this.appointmentId) || other.appointmentId == _this.appointmentId)&&(identical(other.startAt, _this.startAt) || other.startAt == _this.startAt)&&(identical(other.endAt, _this.endAt) || other.endAt == _this.endAt)&&(identical(other.serviceDate, _this.serviceDate) || other.serviceDate == _this.serviceDate)&&(identical(other.serviceName, _this.serviceName) || other.serviceName == _this.serviceName)&&const DeepCollectionEquality().equals(other.dogNames, _this.dogNames)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as BillableAppointment;
  return Object.hash(runtimeType,_this.appointmentId,_this.startAt,_this.endAt,_this.serviceDate,_this.serviceName,const DeepCollectionEquality().hash(_this.dogNames),_this.amount,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as BillableAppointment;
  return 'BillableAppointment(appointmentId: ${_this.appointmentId}, startAt: ${_this.startAt}, endAt: ${_this.endAt}, serviceDate: ${_this.serviceDate}, serviceName: ${_this.serviceName}, dogNames: ${_this.dogNames}, amount: ${_this.amount}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $BillableAppointmentCopyWith<$Res>  {
  factory $BillableAppointmentCopyWith(BillableAppointment value, $Res Function(BillableAppointment) _then) = _$BillableAppointmentCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "appointment_id", required: true, disallowNullValue: true) String appointmentId,@JsonKey(name: "start_at", required: true, disallowNullValue: true, fromJson: BillableAppointment._read_startAt, toJson: BillableAppointment._write_startAt) DateTime startAt,@JsonKey(name: "end_at", required: true, disallowNullValue: true, fromJson: BillableAppointment._read_endAt, toJson: BillableAppointment._write_endAt) DateTime endAt,@JsonKey(name: "service_date", required: true, disallowNullValue: true) String serviceDate,@JsonKey(name: "service_name", required: true, disallowNullValue: true) String serviceName,@JsonKey(name: "dog_names", required: true, disallowNullValue: true) List<String> dogNames,@JsonKey(required: true, disallowNullValue: true) Money amount,@JsonKey(readValue: BillableAppointment._extras, fromJson: BillableAppointment._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$MoneyCopyWith<$Res> get amount;

}
/// @nodoc
class _$BillableAppointmentCopyWithImpl<$Res>
    implements $BillableAppointmentCopyWith<$Res> {
  _$BillableAppointmentCopyWithImpl(this._self, this._then);

  final BillableAppointment _self;
  final $Res Function(BillableAppointment) _then;

/// Create a copy of BillableAppointment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? appointmentId = null,Object? startAt = null,Object? endAt = null,Object? serviceDate = null,Object? serviceName = null,Object? dogNames = null,Object? amount = null,Object? additionalProperties = null,}) {
  return _then(BillableAppointment(
appointmentId: null == appointmentId ? _self.appointmentId : appointmentId // ignore: cast_nullable_to_non_nullable
as String,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,serviceDate: null == serviceDate ? _self.serviceDate : serviceDate // ignore: cast_nullable_to_non_nullable
as String,serviceName: null == serviceName ? _self.serviceName : serviceName // ignore: cast_nullable_to_non_nullable
as String,dogNames: null == dogNames ? _self.dogNames : dogNames // ignore: cast_nullable_to_non_nullable
as List<String>,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of BillableAppointment
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get amount {
  
  return $MoneyCopyWith<$Res>(_self.amount, (value) {
    return _then(_self.copyWith(amount: value));
  });
}
}


/// Adds pattern-matching-related methods to [BillableAppointment].
extension BillableAppointmentPatterns on BillableAppointment {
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
