// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'dog_search_result.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DogSearchResult {


/// Create a copy of DogSearchResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DogSearchResultCopyWith<DogSearchResult> get copyWith => _$DogSearchResultCopyWithImpl<DogSearchResult>(this as DogSearchResult, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DogSearchResult;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DogSearchResult&&(identical(other.dog, _this.dog) || other.dog == _this.dog)&&(identical(other.customerName, _this.customerName) || other.customerName == _this.customerName)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as DogSearchResult;
  return Object.hash(runtimeType,_this.dog,_this.customerName,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as DogSearchResult;
  return 'DogSearchResult(dog: ${_this.dog}, customerName: ${_this.customerName}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $DogSearchResultCopyWith<$Res>  {
  factory $DogSearchResultCopyWith(DogSearchResult value, $Res Function(DogSearchResult) _then) = _$DogSearchResultCopyWithImpl;
@useResult
$Res call({
@JsonKey(required: true, disallowNullValue: true) Dog dog,@JsonKey(name: "customer_name", required: true, disallowNullValue: true) String customerName,@JsonKey(readValue: DogSearchResult._extras, fromJson: DogSearchResult._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$DogCopyWith<$Res> get dog;

}
/// @nodoc
class _$DogSearchResultCopyWithImpl<$Res>
    implements $DogSearchResultCopyWith<$Res> {
  _$DogSearchResultCopyWithImpl(this._self, this._then);

  final DogSearchResult _self;
  final $Res Function(DogSearchResult) _then;

/// Create a copy of DogSearchResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dog = null,Object? customerName = null,Object? additionalProperties = null,}) {
  return _then(DogSearchResult(
dog: null == dog ? _self.dog : dog // ignore: cast_nullable_to_non_nullable
as Dog,customerName: null == customerName ? _self.customerName : customerName // ignore: cast_nullable_to_non_nullable
as String,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of DogSearchResult
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DogCopyWith<$Res> get dog {
  
  return $DogCopyWith<$Res>(_self.dog, (value) {
    return _then(_self.copyWith(dog: value));
  });
}
}


/// Adds pattern-matching-related methods to [DogSearchResult].
extension DogSearchResultPatterns on DogSearchResult {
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
