// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'appointment_preview_billing.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AppointmentPreviewBilling {


/// Create a copy of AppointmentPreviewBilling
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppointmentPreviewBillingCopyWith<AppointmentPreviewBilling> get copyWith => _$AppointmentPreviewBillingCopyWithImpl<AppointmentPreviewBilling>(this as AppointmentPreviewBilling, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AppointmentPreviewBilling;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppointmentPreviewBilling&&(identical(other.qty, _this.qty) || other.qty == _this.qty)&&(identical(other.gross, _this.gross) || other.gross == _this.gross)&&(identical(other.total, _this.total) || other.total == _this.total)&&const DeepCollectionEquality().equals(other.additionalProperties, _this.additionalProperties));
}


@override
int get hashCode {
  final _this = this as AppointmentPreviewBilling;
  return Object.hash(runtimeType,_this.qty,_this.gross,_this.total,const DeepCollectionEquality().hash(_this.additionalProperties));
}

@override
String toString() {
  final _this = this as AppointmentPreviewBilling;
  return 'AppointmentPreviewBilling(qty: ${_this.qty}, gross: ${_this.gross}, total: ${_this.total}, additionalProperties: ${_this.additionalProperties})';
}


}

/// @nodoc
abstract mixin class $AppointmentPreviewBillingCopyWith<$Res>  {
  factory $AppointmentPreviewBillingCopyWith(AppointmentPreviewBilling value, $Res Function(AppointmentPreviewBilling) _then) = _$AppointmentPreviewBillingCopyWithImpl;
@useResult
$Res call({
@JsonKey(required: true, fromJson: AppointmentPreviewBilling._read_qty, toJson: AppointmentPreviewBilling._write_qty) Quantity qty,@JsonKey(required: true, disallowNullValue: true) Money gross,@JsonKey(required: true) AppointmentPreviewDogBillingTotal? total,@JsonKey(readValue: AppointmentPreviewBilling._extras, fromJson: AppointmentPreviewBilling._readExtras, includeToJson: false) Map<String, Object?> additionalProperties
});


$QuantityCopyWith<$Res> get qty;$MoneyCopyWith<$Res> get gross;$AppointmentPreviewDogBillingTotalCopyWith<$Res>? get total;

}
/// @nodoc
class _$AppointmentPreviewBillingCopyWithImpl<$Res>
    implements $AppointmentPreviewBillingCopyWith<$Res> {
  _$AppointmentPreviewBillingCopyWithImpl(this._self, this._then);

  final AppointmentPreviewBilling _self;
  final $Res Function(AppointmentPreviewBilling) _then;

/// Create a copy of AppointmentPreviewBilling
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? qty = null,Object? gross = null,Object? total = freezed,Object? additionalProperties = null,}) {
  return _then(AppointmentPreviewBilling(
qty: null == qty ? _self.qty : qty // ignore: cast_nullable_to_non_nullable
as Quantity,gross: null == gross ? _self.gross : gross // ignore: cast_nullable_to_non_nullable
as Money,total: freezed == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as AppointmentPreviewDogBillingTotal?,additionalProperties: null == additionalProperties ? _self.additionalProperties : additionalProperties // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}
/// Create a copy of AppointmentPreviewBilling
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$QuantityCopyWith<$Res> get qty {
  
  return $QuantityCopyWith<$Res>(_self.qty, (value) {
    return _then(_self.copyWith(qty: value));
  });
}/// Create a copy of AppointmentPreviewBilling
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoneyCopyWith<$Res> get gross {
  
  return $MoneyCopyWith<$Res>(_self.gross, (value) {
    return _then(_self.copyWith(gross: value));
  });
}/// Create a copy of AppointmentPreviewBilling
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppointmentPreviewDogBillingTotalCopyWith<$Res>? get total {
    if (_self.total == null) {
    return null;
  }

  return $AppointmentPreviewDogBillingTotalCopyWith<$Res>(_self.total!, (value) {
    return _then(_self.copyWith(total: value));
  });
}
}


/// Adds pattern-matching-related methods to [AppointmentPreviewBilling].
extension AppointmentPreviewBillingPatterns on AppointmentPreviewBilling {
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
