import 'package:flutter_test/flutter_test.dart';

import 'package:app/features/notes/domain/note.dart';

void main() {
  test('a note with a title can be saved', () {
    expect(NoteRules.validate(const NoteDraft(title: 'A', body: '')), isEmpty);
  });

  for (final (name, draft, field, problem) in [
    (
      'empty title',
      const NoteDraft(title: '', body: ''),
      NoteField.title,
      NoteProblem.required,
    ),
    (
      'blank title',
      const NoteDraft(title: '   ', body: ''),
      NoteField.title,
      NoteProblem.required,
    ),
    (
      'title over 200 characters',
      NoteDraft(title: 'a' * 201, body: ''),
      NoteField.title,
      NoteProblem.tooLong,
    ),
    (
      'text over 10000 characters',
      NoteDraft(title: 'A', body: 'b' * 10001),
      NoteField.body,
      NoteProblem.tooLong,
    ),
  ]) {
    test('refuses a $name', () {
      expect(NoteRules.validate(draft), {field: problem});
    });
  }

  test('counts characters, not UTF-16 units, as the contract does', () {
    expect(NoteRules.validate(NoteDraft(title: '😀' * 200, body: '')), isEmpty);
  });

  test('a route parameter must be a note identifier (MASVS-PLATFORM-1)', () {
    expect(NoteRules.isNoteId('0b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f'), isTrue);
    for (final bad in [
      '',
      '42',
      '../v1/me',
      '0b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5fz',
    ]) {
      expect(NoteRules.isNoteId(bad), isFalse, reason: bad);
    }
  });
}
