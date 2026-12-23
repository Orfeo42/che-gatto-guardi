// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'service_input.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ServiceInput {


/// Create a copy of ServiceInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ServiceInputCopyWith<ServiceInput> get copyWith => _$ServiceInputCopyWithImpl<ServiceInput>(this as ServiceInput, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ServiceInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ServiceInput&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.pricing, _this.pricing) || other.pricing == _this.pricing)&&(identical(other.billingStepMinutes, _this.billingStepMinutes) || other.billingStepMinutes == _this.billingStepMinutes)&&(identical(other.defaultPrice, _this.defaultPrice) || other.defaultPrice == _this.defaultPrice)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as ServiceInput;
  return Object.hash(runtimeType,_this.name,_this.pricing,_this.billingStepMinutes,_this.defaultPrice,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as ServiceInput;
  return 'ServiceInput(name: ${_this.name}, pricing: ${_this.pricing}, billingStepMinutes: ${_this.billingStepMinutes}, defaultPrice: ${_this.defaultPrice}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $ServiceInputCopyWith<$Res>  {
  factory $ServiceInputCopyWith(ServiceInput value, $Res Function(ServiceInput) _then) = _$ServiceInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(required: true, disallowNullValue: true) String name,@JsonKey(required: true, disallowNullValue: true, fromJson: ServiceInput._read_pricing, toJson: ServiceInput._write_pricing) ServicePricing pricing,@JsonKey(name: "billing_step_minutes", required: true, disallowNullValue: true, fromJson: ServiceInput._read_billingStepMinutes, toJson: ServiceInput._write_billingStepMinutes) int billingStepMinutes,@JsonKey(name: "default_price", required: true, disallowNullValue: true) Money defaultPrice,@JsonKey(readValue: ServiceInput._extras, fromJson: ServiceInput._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$MoneyCopyWith<$Res> get defaultPrice;

}
/// @nodoc
class _$ServiceInputCopyWithImpl<$Res>
    implements $ServiceInputCopyWith<$Res> {
  _$ServiceInputCopyWithImpl(this._self, this._then);

  final ServiceInput _self;
  final $Res Function(ServiceInput) _then;

/// Create a copy of ServiceInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? pricing = null,Object? billingStepMinutes = null,Object? defaultPrice = null,Object? additionalProperties = null,}) {
  return _then(ServiceInput(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,pricing: null == pricing ? _self.pricing : pricing // ignore: cast_nullable_to_non_nullable
as ServicePricing,billingStepMinutes: null == billingStepMinutes ? _self.billingStepMinutes : billingStepMinutes // ignore: cast_nullable_to_non_nullable
as int,defaultPrice: null == defaultPrice ? _self.defaultPrice : defaultPrice // ignore: cast_nullable_to_non_nullable
as Money,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of ServiceInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get defaultPrice {
  
  return $MoneyCopyWith<$Res>(_self.defaultPrice, (value) {
    return _then(_self.copyWith(defaultPrice: value));
  });
}
}


/// Adds pattern-matching-related methods to [ServiceInput].
extension ServiceInputPatterns on ServiceInput {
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
