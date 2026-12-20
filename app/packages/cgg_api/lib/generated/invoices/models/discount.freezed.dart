// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'discount.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
Discount _$DiscountFromJson(
  Map<String, dynamic> json
) {
        switch (json['kind']) {
                  case 'percent':
          return PercentDiscount.fromJson(
            json
          );
                case 'amount':
          return AmountDiscount.fromJson(
            json
          );
        
          default:
            throw CheckedFromJsonException(
  json,
  'kind',
  'Discount',
  'Invalid union type "${json['kind']}"!'
);
        }
      
}

/// @nodoc
mixin _$Discount {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Discount);
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Discount()';
}


}

/// @nodoc
class $DiscountCopyWith<$Res>  {
$DiscountCopyWith(Discount _, $Res Function(Discount) __);
}


/// Adds pattern-matching-related methods to [Discount].
extension DiscountPatterns on Discount {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PercentDiscount value)?  asPercentDiscount,TResult Function( AmountDiscount value)?  asAmountDiscount,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PercentDiscount() when asPercentDiscount != null:
return asPercentDiscount(_that);case AmountDiscount() when asAmountDiscount != null:
return asAmountDiscount(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PercentDiscount value)  asPercentDiscount,required TResult Function( AmountDiscount value)  asAmountDiscount,}){
final _that = this;
switch (_that) {
case PercentDiscount():
return asPercentDiscount(_that);case AmountDiscount():
return asAmountDiscount(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PercentDiscount value)?  asPercentDiscount,TResult? Function( AmountDiscount value)?  asAmountDiscount,}){
final _that = this;
switch (_that) {
case PercentDiscount() when asPercentDiscount != null:
return asPercentDiscount(_that);case AmountDiscount() when asAmountDiscount != null:
return asAmountDiscount(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int basisPoints)?  asPercentDiscount,TResult Function( Money amount)?  asAmountDiscount,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PercentDiscount() when asPercentDiscount != null:
return asPercentDiscount(_that.basisPoints);case AmountDiscount() when asAmountDiscount != null:
return asAmountDiscount(_that.amount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int basisPoints)  asPercentDiscount,required TResult Function( Money amount)  asAmountDiscount,}) {final _that = this;
switch (_that) {
case PercentDiscount():
return asPercentDiscount(_that.basisPoints);case AmountDiscount():
return asAmountDiscount(_that.amount);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int basisPoints)?  asPercentDiscount,TResult? Function( Money amount)?  asAmountDiscount,}) {final _that = this;
switch (_that) {
case PercentDiscount() when asPercentDiscount != null:
return asPercentDiscount(_that.basisPoints);case AmountDiscount() when asAmountDiscount != null:
return asAmountDiscount(_that.amount);case _:
  return null;

}
}

}



/// @nodoc
mixin _$PercentDiscount {


/// Create a copy of PercentDiscount
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PercentDiscountCopyWith<PercentDiscount> get copyWith => _$PercentDiscountCopyWithImpl<PercentDiscount>(this as PercentDiscount, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PercentDiscount;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PercentDiscount&&(identical(other.basisPoints, _this.basisPoints) || other.basisPoints == _this.basisPoints)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as PercentDiscount;
  return Object.hash(runtimeType,_this.basisPoints,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as PercentDiscount;
  return 'PercentDiscount(basisPoints: ${_this.basisPoints}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $PercentDiscountCopyWith<$Res> implements $DiscountCopyWith<$Res> {
  factory $PercentDiscountCopyWith(PercentDiscount value, $Res Function(PercentDiscount) _then) = _$PercentDiscountCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: "basis_points", required: true, disallowNullValue: true, fromJson: PercentDiscount._read_basisPoints, toJson: PercentDiscount._write_basisPoints) int basisPoints,@JsonKey(readValue: PercentDiscount._extras, fromJson: PercentDiscount._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});




}
/// @nodoc
class _$PercentDiscountCopyWithImpl<$Res>
    implements $PercentDiscountCopyWith<$Res> {
  _$PercentDiscountCopyWithImpl(this._self, this._then);

  final PercentDiscount _self;
  final $Res Function(PercentDiscount) _then;

/// Create a copy of PercentDiscount
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? basisPoints = null,Object? additionalProperties = null,}) {
  return _then(PercentDiscount(
basisPoints: null == basisPoints ? _self.basisPoints : basisPoints // ignore: cast_nullable_to_non_nullable
as int,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [PercentDiscount].
extension PercentDiscountPatterns on PercentDiscount {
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

/// @nodoc
mixin _$AmountDiscount {


/// Create a copy of AmountDiscount
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AmountDiscountCopyWith<AmountDiscount> get copyWith => _$AmountDiscountCopyWithImpl<AmountDiscount>(this as AmountDiscount, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AmountDiscount;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AmountDiscount&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AmountDiscount;
  return Object.hash(runtimeType,_this.amount,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AmountDiscount;
  return 'AmountDiscount(amount: ${_this.amount}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AmountDiscountCopyWith<$Res> implements $DiscountCopyWith<$Res> {
  factory $AmountDiscountCopyWith(AmountDiscount value, $Res Function(AmountDiscount) _then) = _$AmountDiscountCopyWithImpl;
@useResult
$Res call({
@JsonKey(required: true, disallowNullValue: true) Money amount,@JsonKey(readValue: AmountDiscount._extras, fromJson: AmountDiscount._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$MoneyCopyWith<$Res> get amount;

}
/// @nodoc
class _$AmountDiscountCopyWithImpl<$Res>
    implements $AmountDiscountCopyWith<$Res> {
  _$AmountDiscountCopyWithImpl(this._self, this._then);

  final AmountDiscount _self;
  final $Res Function(AmountDiscount) _then;

/// Create a copy of AmountDiscount
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? amount = null,Object? additionalProperties = null,}) {
  return _then(AmountDiscount(
amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of AmountDiscount
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get amount {
  
  return $MoneyCopyWith<$Res>(_self.amount, (value) {
    return _then(_self.copyWith(amount: value));
  });
}
}


/// Adds pattern-matching-related methods to [AmountDiscount].
extension AmountDiscountPatterns on AmountDiscount {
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
