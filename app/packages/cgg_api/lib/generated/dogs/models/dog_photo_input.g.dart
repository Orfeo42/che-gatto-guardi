// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_photo_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogPhotoInput _$DogPhotoInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['photo'],
    disallowNullValues: const ['photo'],
  );
  return DogPhotoInput(
    photo: json['photo'] as String,
    additionalProperties:
        DogPhotoInput._extras(json, 'additionalProperties') == null
        ? const {}
        : DogPhotoInput._readExtras(
            DogPhotoInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DogPhotoInputToJson(DogPhotoInput instance) =>
    <String, dynamic>{'photo': instance.photo};
