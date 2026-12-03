//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_import

import 'package:one_of_serializer/any_of_serializer.dart';
import 'package:one_of_serializer/one_of_serializer.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/json_object.dart';
import 'package:built_value/serializer.dart';
import 'package:built_value/standard_json_plugin.dart';
import 'package:built_value/iso_8601_date_time_serializer.dart';
import 'package:api_client/src/date_serializer.dart';
import 'package:api_client/src/model/date.dart';

import 'package:api_client/src/model/error_code.dart';
import 'package:api_client/src/model/field_error.dart';
import 'package:api_client/src/model/health.dart';
import 'package:api_client/src/model/note.dart';
import 'package:api_client/src/model/note_create.dart';
import 'package:api_client/src/model/note_page.dart';
import 'package:api_client/src/model/note_update.dart';
import 'package:api_client/src/model/problem.dart';
import 'package:api_client/src/model/session.dart';
import 'package:api_client/src/model/user.dart';

part 'serializers.g.dart';

@SerializersFor([
  ErrorCode,
  FieldError,
  Health,
  Note,
  NoteCreate,
  NotePage,
  NoteUpdate,
  Problem,
  Session,
  User,
])
Serializers serializers = (_$serializers.toBuilder()
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(FieldError)]),
        () => ListBuilder<FieldError>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(Note)]),
        () => ListBuilder<Note>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(String)]),
        () => ListBuilder<String>(),
      )
      ..add(const OneOfSerializer())
      ..add(const AnyOfSerializer())
      ..add(const DateSerializer())
      ..add(Iso8601DateTimeSerializer())
    ).build();

Serializers standardSerializers =
    (serializers.toBuilder()..addPlugin(StandardJsonPlugin())).build();
