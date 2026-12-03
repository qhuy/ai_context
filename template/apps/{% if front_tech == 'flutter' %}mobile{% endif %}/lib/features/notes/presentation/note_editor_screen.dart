import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/core/auth/auth_providers.dart';
import 'package:app/features/notes/application/notes_providers.dart';
import 'package:app/features/notes/domain/note.dart';
import 'package:app/features/notes/presentation/note_form.dart';
import 'package:app/features/notes/presentation/note_texts.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/state_view.dart';
import 'package:app/ui/partials/app_page.dart';
import 'package:app/ui/primitives/app_button.dart';

/// Creation ([noteId] null) or edition of a note. The form keeps the version
/// that filled it: a later reading never overwrites what is being typed.
class NoteEditorScreen extends ConsumerWidget {
  const NoteEditorScreen({this.noteId, super.key});

  final String? noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final id = noteId;
    final back = AppButton(
      label: l10n.commonCancel,
      icon: LucideIcons.arrowLeft,
      variant: AppButtonVariant.ghost,
      onPressed: () => leaveEditor(context),
    );
    if (id == null) {
      return AppPage(
        title: l10n.notesNewTitle,
        leading: back,
        body: const NoteForm(noteId: null, initial: null),
      );
    }
    final key = (epoch: ref.watch(sessionEpochProvider), id: id);
    final note = ref.watch(noteProvider(key));
    return AppPage(
      title: l10n.notesEditTitle,
      leading: back,
      body: StateView<Note>(
        value: note,
        errorText: (error) => noteErrorText(l10n, error),
        onRetry: note.error is InvalidNoteId
            ? null
            : () => ref.invalidate(noteProvider(key)),
        data: (note) =>
            NoteForm(key: ValueKey(note.id), noteId: note.id, initial: note),
      ),
    );
  }
}
