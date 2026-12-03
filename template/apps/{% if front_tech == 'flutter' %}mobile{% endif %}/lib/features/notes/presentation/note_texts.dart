import 'package:app/core/api/error_text.dart';
import 'package:app/features/notes/domain/note.dart';
import 'package:app/l10n/app_localizations.dart';

/// Texts of the errors of the notes screens.
({String message, String? reference}) noteErrorText(
  AppLocalizations l10n,
  Object error,
) => error is InvalidNoteId
    ? (message: l10n.notesInvalidLink, reference: null)
    : apiErrorText(l10n, error);

String noteProblemText(
  AppLocalizations l10n,
  NoteField field,
  NoteProblem problem,
) => switch ((field, problem)) {
  (NoteField.title, NoteProblem.required) => l10n.notesTitleRequired,
  (NoteField.title, NoteProblem.tooLong) => l10n.notesTitleTooLong(
    NoteRules.titleMax,
  ),
  (NoteField.body, _) => l10n.notesBodyTooLong(NoteRules.bodyMax),
};
