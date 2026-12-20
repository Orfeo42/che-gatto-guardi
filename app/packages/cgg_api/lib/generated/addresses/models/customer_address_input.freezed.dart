// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'customer_address_input.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CustomerAddressInput {


/// Create a copy of CustomerAddressInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CustomerAddressInputCopyWith<CustomerAddressInput> get copyWith => _$CustomerAddressInputCopyWithImpl<CustomerAddressInput>(this as CustomerAddressInput, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CustomerAddressInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CustomerAddressInput&&(identical(other.label, _this.label) || other.label == _this.label)&&(identical(other.street, _this.street) || other.street == _this.street)&&(identical(other.city, _this.city) || other.city == _this.city)&&(identical(other.zip, _this.zip) || other.zip == _this.zip)&&(identical(other.notes, _this.notes) || other.notes == _this.notes)&&(identical(other.isDefault, _this.isDefault) || other.isDefault == _this.isDefault)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as CustomerAddressInput;
  return Object.hash(runtimeType,_this.label,_this.street,_this.city,_this.zip,_this.notes,_this.isDefault,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as CustomerAddressInput;
  return 'CustomerAddressInput(label: ${_this.label}, street: ${_this.street}, city: ${_this.city}, zip: ${_this.zip}, notes: ${_this.notes}, isDefault: ${_this.isDefault}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $CustomerAddressInputCopyWith<$Res>  {
  factory $CustomerAddressInputCopyWith(CustomerAddressInput value, $Res Function(CustomerAddressInput) _then) = _$CustomerAddressInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(required: true, disallowNullValue: true) String label,@JsonKey(required: true, disallowNullValue: true) String street,@JsonKey(required: true, disallowNullValue: true) String city,@JsonKey(required: true, disallowNullValue: true) String zip,@JsonKey(includeIfNull: false) String? notes,@JsonKey(name: "is_default", disallowNullValue: true, readValue: CustomerAddressInput._presentValue, fromJson: CustomerAddressInput._read_isDefault, toJson: CustomerAddressInput._write_isDefault) bool isDefault,@JsonKey(readValue: CustomerAddressInput._extras, fromJson: CustomerAddressInput._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});




}
/// @nodoc
class _$CustomerAddressInputCopyWithImpl<$Res>
    implements $CustomerAddressInputCopyWith<$Res> {
  _$CustomerAddressInputCopyWithImpl(this._self, this._then);

  final CustomerAddressInput _self;
  final $Res Function(CustomerAddressInput) _then;

/// Create a copy of CustomerAddressInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? label = null,Object? street = null,Object? city = null,Object? zip = null,Object? notes = freezed,Object? isDefault = null,Object? additionalProperties = null,}) {
  return _then(CustomerAddressInput(
label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,street: null == street ? _self.street : street // ignore: cast_nullable_to_non_nullable
as String,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,zip: null == zip ? _self.zip : zip // ignore: cast_nullable_to_non_nullable
as String,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,isDefault: null == isDefault ? _self.isDefault : isDefault // ignore: cast_nullable_to_non_nullable
as bool,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [CustomerAddressInput].
extension CustomerAddressInputPatterns on CustomerAddressInput {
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
