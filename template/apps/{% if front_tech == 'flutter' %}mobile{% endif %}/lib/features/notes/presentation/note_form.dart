import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/core/auth/auth_providers.dart';
import 'package:app/features/notes/application/notes_providers.dart';
import 'package:app/features/notes/domain/note.dart';
import 'package:app/features/notes/presentation/note_texts.dart';
import 'package:app/features/notes/presentation/notes_screen.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/message_panel.dart';
import 'package:app/ui/primitives/app_button.dart';
import 'package:app/ui/primitives/app_text_field.dart';
import 'package:app/ui/primitives/tokens.dart';

/// Form of a note: title and text, validated by the rules of the contract
/// before any request; while it saves or deletes, nothing can be changed.
class NoteForm extends ConsumerStatefulWidget {
  const NoteForm({required this.noteId, required this.initial, super.key});

  final String? noteId;
  final Note? initial;

  @override
  ConsumerState<NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends ConsumerState<NoteForm> {
  late final TextEditingController _title = TextEditingController(
    text: widget.initial?.title ?? '',
  );
  late final TextEditingController _body = TextEditingController(
    text: widget.initial?.body ?? '',
  );

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  NoteDraft get _draft => NoteDraft(title: _title.text, body: _body.text);

  Future<void> _confirmDelete(NoteEditor editor) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showShadDialog<bool>(
      context: context,
      builder: (context) => ShadDialog.alert(
        title: Text(l10n.notesDeleteConfirmTitle),
        actions: [
          AppButton(
            label: l10n.commonCancel,
            variant: AppButtonVariant.outline,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          AppButton(
            label: l10n.notesDeleteConfirmButton,
            variant: AppButtonVariant.destructive,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await editor.delete();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = noteEditorProvider((
      epoch: ref.watch(sessionEpochProvider),
      id: widget.noteId,
    ));
    final state = ref.watch(provider);
    final editor = ref.read(provider.notifier);
    ref.listen(provider, (_, next) {
      if (next is EditorDone && context.mounted) leaveEditor(context);
    });
    final busy = state is EditorSaving || state is EditorDeleting;
    final problems = state is EditorInvalid
        ? state.problems
        : const <NoteField, NoteProblem>{};
    String? problem(NoteField field) {
      final found = problems[field];
      return found == null ? null : noteProblemText(l10n, field, found);
    }

    final failure = state is EditorFailed ? state.error : null;
    final failureText = failure == null ? null : noteErrorText(l10n, failure);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: l10n.notesTitleLabel,
            controller: _title,
            enabled: !busy,
            error: problem(NoteField.title),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: Space.md),
          AppTextField(
            label: l10n.notesBodyLabel,
            controller: _body,
            enabled: !busy,
            error: problem(NoteField.body),
            minLines: 5,
            maxLines: 12,
          ),
          if (failureText != null) ...[
            const SizedBox(height: Space.md),
            MessagePanel(
              message: failureText.message,
              reference: failureText.reference,
              isError: true,
            ),
          ],
          const SizedBox(height: Space.lg),
          AppButton(
            label: state is EditorSaving
                ? l10n.notesSaving
                : l10n.notesSaveButton,
            busy: state is EditorSaving,
            expand: true,
            onPressed: busy ? null : () => editor.save(_draft),
          ),
          if (widget.noteId != null) ...[
            const SizedBox(height: Space.sm),
            AppButton(
              label: l10n.notesDeleteButton,
              variant: AppButtonVariant.destructive,
              busy: state is EditorDeleting,
              expand: true,
              onPressed: busy ? null : () => _confirmDelete(editor),
            ),
          ],
        ],
      ),
    );
  }
}

/// Back to the previous page, or to the list when the editor was opened
/// directly (a link).
void leaveEditor(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(NotesScreen.path);
  }
}
