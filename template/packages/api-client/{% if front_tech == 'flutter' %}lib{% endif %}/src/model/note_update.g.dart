// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'note_update.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$NoteUpdate extends NoteUpdate {
  @override
  final String? title;
  @override
  final String? body;

  factory _$NoteUpdate([void Function(NoteUpdateBuilder)? updates]) =>
      (NoteUpdateBuilder()..update(updates))._build();

  _$NoteUpdate._({this.title, this.body}) : super._();
  @override
  NoteUpdate rebuild(void Function(NoteUpdateBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  NoteUpdateBuilder toBuilder() => NoteUpdateBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is NoteUpdate && title == other.title && body == other.body;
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
    return (newBuiltValueToStringHelper(r'NoteUpdate')
          ..add('title', title)
          ..add('body', body))
        .toString();
  }
}

class NoteUpdateBuilder implements Builder<NoteUpdate, NoteUpdateBuilder> {
  _$NoteUpdate? _$v;

  String? _title;
  String? get title => _$this._title;
  set title(String? title) => _$this._title = title;

  String? _body;
  String? get body => _$this._body;
  set body(String? body) => _$this._body = body;

  NoteUpdateBuilder() {
    NoteUpdate._defaults(this);
  }

  NoteUpdateBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _title = $v.title;
      _body = $v.body;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(NoteUpdate other) {
    _$v = other as _$NoteUpdate;
  }

  @override
  void update(void Function(NoteUpdateBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  NoteUpdate build() => _build();

  _$NoteUpdate _build() {
    final _$result = _$v ?? _$NoteUpdate._(title: title, body: body);
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
