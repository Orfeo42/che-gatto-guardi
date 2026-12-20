// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'invoice_update_input.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$InvoiceUpdateInput {


/// Create a copy of InvoiceUpdateInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InvoiceUpdateInputCopyWith<InvoiceUpdateInput> get copyWith => _$InvoiceUpdateInputCopyWithImpl<InvoiceUpdateInput>(this as InvoiceUpdateInput, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as InvoiceUpdateInput;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InvoiceUpdateInput&&(identical(other.discount, _this.discount) || other.discount == _this.discount)&&(identical(other.discountReason, _this.discountReason) || other.discountReason == _this.discountReason)&&const DeepCollectionEquality().equals(other.rowDiscounts, _this.rowDiscounts)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as InvoiceUpdateInput;
  return Object.hash(runtimeType,_this.discount,_this.discountReason,const DeepCollectionEquality().hash(_this.rowDiscounts),const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as InvoiceUpdateInput;
  return 'InvoiceUpdateInput(discount: ${_this.discount}, discountReason: ${_this.discountReason}, rowDiscounts: ${_this.rowDiscounts}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $InvoiceUpdateInputCopyWith<$Res>  {
  factory $InvoiceUpdateInputCopyWith(InvoiceUpdateInput value, $Res Function(InvoiceUpdateInput) _then) = _$InvoiceUpdateInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(disallowNullValue: true, includeIfNull: false) Discount? discount,@JsonKey(name: "discount_reason", disallowNullValue: true, includeIfNull: false) String? discountReason,@JsonKey(name: "row_discounts", disallowNullValue: true, includeIfNull: false) List<RowDiscountInput>? rowDiscounts,@JsonKey(readValue: InvoiceUpdateInput._extras, fromJson: InvoiceUpdateInput._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$DiscountCopyWith<$Res>? get discount;

}
/// @nodoc
class _$InvoiceUpdateInputCopyWithImpl<$Res>
    implements $InvoiceUpdateInputCopyWith<$Res> {
  _$InvoiceUpdateInputCopyWithImpl(this._self, this._then);

  final InvoiceUpdateInput _self;
  final $Res Function(InvoiceUpdateInput) _then;

/// Create a copy of InvoiceUpdateInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? discount = freezed,Object? discountReason = freezed,Object? rowDiscounts = freezed,Object? additionalProperties = null,}) {
  return _then(InvoiceUpdateInput(
discount: freezed == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as Discount?,discountReason: freezed == discountReason ? _self.discountReason : discountReason // ignore: cast_nullable_to_non_nullable
as String?,rowDiscounts: freezed == rowDiscounts ? _self.rowDiscounts : rowDiscounts // ignore: cast_nullable_to_non_nullable
as List<RowDiscountInput>?,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of InvoiceUpdateInput
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DiscountCopyWith<$Res>? get discount {
    if (_self.discount == null) {
    return null;
  }

  return $DiscountCopyWith<$Res>(_self.discount!, (value) {
    return _then(_self.copyWith(discount: value));
  });
}
}


/// Adds pattern-matching-related methods to [InvoiceUpdateInput].
extension InvoiceUpdateInputPatterns on InvoiceUpdateInput {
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
