//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'error_code.g.dart';

/// Stable error code, translated by the front into a message.
class ErrorCode extends EnumClass {

  @BuiltValueEnumConst(wireName: r'bad_request')
  static const ErrorCode badRequest = _$badRequest;
  @BuiltValueEnumConst(wireName: r'invalid_cursor')
  static const ErrorCode invalidCursor = _$invalidCursor;
  @BuiltValueEnumConst(wireName: r'unauthenticated')
  static const ErrorCode unauthenticated = _$unauthenticated;
  @BuiltValueEnumConst(wireName: r'forbidden')
  static const ErrorCode forbidden = _$forbidden;
  @BuiltValueEnumConst(wireName: r'csrf_failed')
  static const ErrorCode csrfFailed = _$csrfFailed;
  @BuiltValueEnumConst(wireName: r'not_found')
  static const ErrorCode notFound = _$notFound;
  @BuiltValueEnumConst(wireName: r'method_not_allowed')
  static const ErrorCode methodNotAllowed = _$methodNotAllowed;
  @BuiltValueEnumConst(wireName: r'payload_too_large')
  static const ErrorCode payloadTooLarge = _$payloadTooLarge;
  @BuiltValueEnumConst(wireName: r'unsupported_media_type')
  static const ErrorCode unsupportedMediaType = _$unsupportedMediaType;
  @BuiltValueEnumConst(wireName: r'validation_failed')
  static const ErrorCode validationFailed = _$validationFailed;
  @BuiltValueEnumConst(wireName: r'rate_limited')
  static const ErrorCode rateLimited = _$rateLimited;
  @BuiltValueEnumConst(wireName: r'internal_error')
  static const ErrorCode internalError = _$internalError;
  @BuiltValueEnumConst(wireName: r'unavailable')
  static const ErrorCode unavailable = _$unavailable;

  static Serializer<ErrorCode> get serializer => _$errorCodeSerializer;

  const ErrorCode._(String name): super(name);

  static BuiltSet<ErrorCode> get values => _$values;
  static ErrorCode valueOf(String name) => _$valueOf(name);
}

/// Optionally, enum_class can generate a mixin to go with your enum for use
/// with Angular. It exposes your enum constants as getters. So, if you mix it
/// in to your Dart component class, the values become available to the
/// corresponding Angular template.
///
/// Trigger mixin generation by writing a line like this one next to your enum.
abstract class ErrorCodeMixin = Object with _$ErrorCodeMixin;

