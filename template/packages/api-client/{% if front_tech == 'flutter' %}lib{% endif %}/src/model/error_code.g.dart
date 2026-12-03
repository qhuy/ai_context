// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'error_code.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

const ErrorCode _$badRequest = const ErrorCode._('badRequest');
const ErrorCode _$invalidCursor = const ErrorCode._('invalidCursor');
const ErrorCode _$unauthenticated = const ErrorCode._('unauthenticated');
const ErrorCode _$forbidden = const ErrorCode._('forbidden');
const ErrorCode _$csrfFailed = const ErrorCode._('csrfFailed');
const ErrorCode _$notFound = const ErrorCode._('notFound');
const ErrorCode _$methodNotAllowed = const ErrorCode._('methodNotAllowed');
const ErrorCode _$payloadTooLarge = const ErrorCode._('payloadTooLarge');
const ErrorCode _$unsupportedMediaType = const ErrorCode._(
  'unsupportedMediaType',
);
const ErrorCode _$validationFailed = const ErrorCode._('validationFailed');
const ErrorCode _$rateLimited = const ErrorCode._('rateLimited');
const ErrorCode _$internalError = const ErrorCode._('internalError');
const ErrorCode _$unavailable = const ErrorCode._('unavailable');

ErrorCode _$valueOf(String name) {
  switch (name) {
    case 'badRequest':
      return _$badRequest;
    case 'invalidCursor':
      return _$invalidCursor;
    case 'unauthenticated':
      return _$unauthenticated;
    case 'forbidden':
      return _$forbidden;
    case 'csrfFailed':
      return _$csrfFailed;
    case 'notFound':
      return _$notFound;
    case 'methodNotAllowed':
      return _$methodNotAllowed;
    case 'payloadTooLarge':
      return _$payloadTooLarge;
    case 'unsupportedMediaType':
      return _$unsupportedMediaType;
    case 'validationFailed':
      return _$validationFailed;
    case 'rateLimited':
      return _$rateLimited;
    case 'internalError':
      return _$internalError;
    case 'unavailable':
      return _$unavailable;
    default:
      throw ArgumentError(name);
  }
}

final BuiltSet<ErrorCode> _$values = BuiltSet<ErrorCode>(const <ErrorCode>[
  _$badRequest,
  _$invalidCursor,
  _$unauthenticated,
  _$forbidden,
  _$csrfFailed,
  _$notFound,
  _$methodNotAllowed,
  _$payloadTooLarge,
  _$unsupportedMediaType,
  _$validationFailed,
  _$rateLimited,
  _$internalError,
  _$unavailable,
]);

class _$ErrorCodeMeta {
  const _$ErrorCodeMeta();
  ErrorCode get badRequest => _$badRequest;
  ErrorCode get invalidCursor => _$invalidCursor;
  ErrorCode get unauthenticated => _$unauthenticated;
  ErrorCode get forbidden => _$forbidden;
  ErrorCode get csrfFailed => _$csrfFailed;
  ErrorCode get notFound => _$notFound;
  ErrorCode get methodNotAllowed => _$methodNotAllowed;
  ErrorCode get payloadTooLarge => _$payloadTooLarge;
  ErrorCode get unsupportedMediaType => _$unsupportedMediaType;
  ErrorCode get validationFailed => _$validationFailed;
  ErrorCode get rateLimited => _$rateLimited;
  ErrorCode get internalError => _$internalError;
  ErrorCode get unavailable => _$unavailable;
  ErrorCode valueOf(String name) => _$valueOf(name);
  BuiltSet<ErrorCode> get values => _$values;
}

mixin _$ErrorCodeMixin {
  // ignore: non_constant_identifier_names
  _$ErrorCodeMeta get ErrorCode => const _$ErrorCodeMeta();
}

Serializer<ErrorCode> _$errorCodeSerializer = _$ErrorCodeSerializer();

class _$ErrorCodeSerializer implements PrimitiveSerializer<ErrorCode> {
  static const Map<String, Object> _toWire = const <String, Object>{
    'badRequest': 'bad_request',
    'invalidCursor': 'invalid_cursor',
    'unauthenticated': 'unauthenticated',
    'forbidden': 'forbidden',
    'csrfFailed': 'csrf_failed',
    'notFound': 'not_found',
    'methodNotAllowed': 'method_not_allowed',
    'payloadTooLarge': 'payload_too_large',
    'unsupportedMediaType': 'unsupported_media_type',
    'validationFailed': 'validation_failed',
    'rateLimited': 'rate_limited',
    'internalError': 'internal_error',
    'unavailable': 'unavailable',
  };
  static const Map<Object, String> _fromWire = const <Object, String>{
    'bad_request': 'badRequest',
    'invalid_cursor': 'invalidCursor',
    'unauthenticated': 'unauthenticated',
    'forbidden': 'forbidden',
    'csrf_failed': 'csrfFailed',
    'not_found': 'notFound',
    'method_not_allowed': 'methodNotAllowed',
    'payload_too_large': 'payloadTooLarge',
    'unsupported_media_type': 'unsupportedMediaType',
    'validation_failed': 'validationFailed',
    'rate_limited': 'rateLimited',
    'internal_error': 'internalError',
    'unavailable': 'unavailable',
  };

  @override
  final Iterable<Type> types = const <Type>[ErrorCode];
  @override
  final String wireName = 'ErrorCode';

  @override
  Object serialize(
    Serializers serializers,
    ErrorCode object, {
    FullType specifiedType = FullType.unspecified,
  }) => _toWire[object.name] ?? object.name;

  @override
  ErrorCode deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) => ErrorCode.valueOf(
    _fromWire[serialized] ?? (serialized is String ? serialized : ''),
  );
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
