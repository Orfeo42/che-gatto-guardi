// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'invoice_generate_input.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$InvoiceGenerateInput {


/// Create a copy of InvoiceGenerateInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InvoiceGenerateInputCopyWith<InvoiceGenerateInput> get copyWith => _$InvoiceGenerateInputCopyWithImpl<InvoiceGenerateInput>(this as InvoiceGenerateInput, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as InvoiceGenerateInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InvoiceGenerateInput&&(identical(other.customerId, _this.customerId) || other.customerId == _this.customerId)&&const DeepCollectionEquality().equals(other.appointmentIds, _this.appointmentIds)&&(identical(other.expectedTotal, _this.expectedTotal) || other.expectedTotal == _this.expectedTotal)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as InvoiceGenerateInput;
  return Object.hash(runtimeType,_this.customerId,const DeepCollectionEquality().hash(_this.appointmentIds),_this.expectedTotal,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as InvoiceGenerateInput;
  return 'InvoiceGenerateInput(customerId: ${_this.customerId}, appointmentIds: ${_this.appointmentIds}, expectedTotal: ${_this.expectedTotal}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $InvoiceGenerateInputCopyWith<$Res>  {
  factory $InvoiceGenerateInputCopyWith(InvoiceGenerateInput value, $Res Function(InvoiceGenerateInput) _then) = _$InvoiceGenerateInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "customer_id", required: true, disallowNullValue: true) String customerId,@JsonKey(name: "appointment_ids", required: true, disallowNullValue: true) List<String> appointmentIds,@JsonKey(name: "expected_total", required: true, disallowNullValue: true) Money expectedTotal,@JsonKey(readValue: InvoiceGenerateInput._extras, fromJson: InvoiceGenerateInput._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$MoneyCopyWith<$Res> get expectedTotal;

}
/// @nodoc
class _$InvoiceGenerateInputCopyWithImpl<$Res>
    implements $InvoiceGenerateInputCopyWith<$Res> {
  _$InvoiceGenerateInputCopyWithImpl(this._self, this._then);

  final InvoiceGenerateInput _self;
  final $Res Function(InvoiceGenerateInput) _then;

/// Create a copy of InvoiceGenerateInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? customerId = null,Object? appointmentIds = null,Object? expectedTotal = null,Object? additionalProperties = null,}) {
  return _then(InvoiceGenerateInput(
customerId: null == customerId ? _self.customerId : customerId // ignore: cast_nullable_to_non_nullable
as String,appointmentIds: null == appointmentIds ? _self.appointmentIds : appointmentIds // ignore: cast_nullable_to_non_nullable
as List<String>,expectedTotal: null == expectedTotal ? _self.expectedTotal : expectedTotal // ignore: cast_nullable_to_non_nullable
as Money,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of InvoiceGenerateInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get expectedTotal {
  
  return $MoneyCopyWith<$Res>(_self.expectedTotal, (value) {
    return _then(_self.copyWith(expectedTotal: value));
  });
}
}


/// Adds pattern-matching-related methods to [InvoiceGenerateInput].
extension InvoiceGenerateInputPatterns on InvoiceGenerateInput {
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
