// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'serializers.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

Serializers _$serializers =
    (Serializers().toBuilder()
          ..add(ErrorCode.serializer)
          ..add(FieldError.serializer)
          ..add(Health.serializer)
          ..add(HealthStatusEnum.serializer)
          ..add(Note.serializer)
          ..add(NoteCreate.serializer)
          ..add(NotePage.serializer)
          ..add(NoteUpdate.serializer)
          ..add(Problem.serializer)
          ..add(Session.serializer)
          ..add(User.serializer)
          ..addBuilderFactory(
            const FullType(BuiltList, const [const FullType(FieldError)]),
            () => ListBuilder<FieldError>(),
          )
          ..addBuilderFactory(
            const FullType(BuiltList, const [const FullType(Note)]),
            () => ListBuilder<Note>(),
          )
          ..addBuilderFactory(
            const FullType(BuiltList, const [const FullType(String)]),
            () => ListBuilder<String>(),
          ))
        .build();

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
