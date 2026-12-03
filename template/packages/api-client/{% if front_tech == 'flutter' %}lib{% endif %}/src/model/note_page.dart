//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:api_client/src/model/note.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'note_page.g.dart';

/// NotePage
///
/// Properties:
/// * [items] 
/// * [nextCursor] - Cursor of the next page; null on the last page.
@BuiltValue()
abstract class NotePage implements Built<NotePage, NotePageBuilder> {
  @BuiltValueField(wireName: r'items')
  BuiltList<Note> get items;

  /// Cursor of the next page; null on the last page.
  @BuiltValueField(wireName: r'nextCursor')
  String? get nextCursor;

  NotePage._();

  factory NotePage([void updates(NotePageBuilder b)]) = _$NotePage;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(NotePageBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<NotePage> get serializer => _$NotePageSerializer();
}

class _$NotePageSerializer implements PrimitiveSerializer<NotePage> {
  @override
  final Iterable<Type> types = const [NotePage, _$NotePage];

  @override
  final String wireName = r'NotePage';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    NotePage object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'items';
    yield serializers.serialize(
      object.items,
      specifiedType: const FullType(BuiltList, [FullType(Note)]),
    );
    yield r'nextCursor';
    yield object.nextCursor == null ? null : serializers.serialize(
      object.nextCursor,
      specifiedType: const FullType.nullable(String),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    NotePage object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required NotePageBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'items':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(Note)]),
          ) as BuiltList<Note>;
          result.items.replace(valueDes);
          break;
        case r'nextCursor':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(String),
          ) as String?;
          if (valueDes == null) continue;
          result.nextCursor = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  NotePage deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = NotePageBuilder();
    final serializedList = (serialized as Iterable<Object?>).toList();
    final unhandled = <Object?>[];
    _deserializeProperties(
      serializers,
      serialized,
      specifiedType: specifiedType,
      serializedList: serializedList,
      unhandled: unhandled,
      result: result,
    );
    return result.build();
  }
}


