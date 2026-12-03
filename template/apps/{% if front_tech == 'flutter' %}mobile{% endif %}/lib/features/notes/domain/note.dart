import 'package:meta/meta.dart';

/// A note of the signed-in user (example module, ARC-4).
@immutable
final class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String body;
  final DateTime updatedAt;
}

/// One page of the list, and the cursor of the next one (null on the last).
@immutable
final class NotePage {
  const NotePage({required this.items, required this.nextCursor});

  final List<Note> items;
  final String? nextCursor;
}

/// What the form holds before it is saved.
@immutable
final class NoteDraft {
  const NoteDraft({required this.title, required this.body});

  final String title;
  final String body;
}

enum NoteField { title, body }

enum NoteProblem { required, tooLong }

/// Limits of the contract (apps/api/openapi.yaml, NoteCreate), counted in
/// characters as JSON Schema does.
abstract final class NoteRules {
  static const int titleMax = 200;
  static const int bodyMax = 10000;

  /// Problems of [draft], field by field; empty when it can be saved.
  static Map<NoteField, NoteProblem> validate(NoteDraft draft) => {
    if (draft.title.trim().isEmpty)
      NoteField.title: NoteProblem.required
    else if (draft.title.runes.length > titleMax)
      NoteField.title: NoteProblem.tooLong,
    if (draft.body.runes.length > bodyMax) NoteField.body: NoteProblem.tooLong,
  };

  static final RegExp _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// A route parameter is validated before any request (MASVS-PLATFORM-1).
  static bool isNoteId(String value) => _uuid.hasMatch(value);
}

/// The address of a note does not hold a note identifier.
final class InvalidNoteId implements Exception {
  const InvalidNoteId();
}
