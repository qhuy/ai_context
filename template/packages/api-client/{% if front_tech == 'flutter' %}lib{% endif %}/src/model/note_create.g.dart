// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'note_create.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$NoteCreate extends NoteCreate {
  @override
  final String title;
  @override
  final String? body;

  factory _$NoteCreate([void Function(NoteCreateBuilder)? updates]) =>
      (NoteCreateBuilder()..update(updates))._build();

  _$NoteCreate._({required this.title, this.body}) : super._();
  @override
  NoteCreate rebuild(void Function(NoteCreateBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  NoteCreateBuilder toBuilder() => NoteCreateBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is NoteCreate && title == other.title && body == other.body;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, title.hashCode);
    _$hash = $jc(_$hash, body.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'NoteCreate')
          ..add('title', title)
          ..add('body', body))
        .toString();
  }
}

class NoteCreateBuilder implements Builder<NoteCreate, NoteCreateBuilder> {
  _$NoteCreate? _$v;

  String? _title;
  String? get title => _$this._title;
  set title(String? title) => _$this._title = title;

  String? _body;
  String? get body => _$this._body;
  set body(String? body) => _$this._body = body;

  NoteCreateBuilder() {
    NoteCreate._defaults(this);
  }

  NoteCreateBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _title = $v.title;
      _body = $v.body;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(NoteCreate other) {
    _$v = other as _$NoteCreate;
  }

  @override
  void update(void Function(NoteCreateBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  NoteCreate build() => _build();

  _$NoteCreate _build() {
    final _$result =
        _$v ??
        _$NoteCreate._(
          title: BuiltValueNullFieldError.checkNotNull(
            title,
            r'NoteCreate',
            'title',
          ),
          body: body,
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
