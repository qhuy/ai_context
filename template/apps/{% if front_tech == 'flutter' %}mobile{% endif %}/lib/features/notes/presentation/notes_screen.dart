import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/core/auth/auth_providers.dart';
import 'package:app/features/notes/application/notes_providers.dart';
import 'package:app/features/notes/presentation/note_row.dart';
import 'package:app/features/notes/presentation/note_texts.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/message_panel.dart';
import 'package:app/ui/common/state_view.dart';
import 'package:app/ui/partials/app_page.dart';
import 'package:app/ui/primitives/app_button.dart';
import 'package:app/ui/primitives/tokens.dart';

/// List of the notes (loading, error, empty, success), virtualised.
class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  static const path = '/notes';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final epoch = ref.watch(sessionEpochProvider);
    final notes = ref.watch(notesListProvider(epoch));
    void create() => context.push('$path/new');
    return AppPage(
      title: l10n.notesListTitle,
      actions: [
        AppButton(
          label: l10n.notesNewButton,
          icon: LucideIcons.plus,
          onPressed: create,
        ),
      ],
      body: StateView<NotesListState>(
        value: notes,
        isEmpty: (state) => state.items.isEmpty,
        emptyText: l10n.notesEmpty,
        emptyActionLabel: l10n.notesNewButton,
        onEmptyAction: create,
        errorText: (error) => noteErrorText(l10n, error),
        onRetry: () => ref.invalidate(notesListProvider(epoch)),
        data: (state) => _NoteList(epoch: epoch, state: state),
      ),
    );
  }
}

class _NoteList extends ConsumerWidget {
  const _NoteList({required this.epoch, required this.state});

  final int epoch;
  final NotesListState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final more = state.hasMore ? 1 : 0;
    return ListView.builder(
      padding: const EdgeInsets.all(Space.md),
      itemCount: state.items.length + more,
      itemBuilder: (context, index) {
        if (index == state.items.length) {
          final error = state.moreError;
          return Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: error == null
                ? AppButton(
                    label: l10n.notesLoadMore,
                    busy: state.loadingMore,
                    variant: AppButtonVariant.ghost,
                    onPressed: () =>
                        ref.read(notesListProvider(epoch).notifier).loadMore(),
                  )
                : MessagePanel(
                    message: noteErrorText(l10n, error).message,
                    reference: noteErrorText(l10n, error).reference,
                    isError: true,
                    actionLabel: l10n.commonRetry,
                    onAction: () =>
                        ref.read(notesListProvider(epoch).notifier).loadMore(),
                  ),
          );
        }
        final note = state.items[index];
        return Padding(
          key: ValueKey(note.id),
          padding: const EdgeInsets.only(bottom: Space.sm),
          child: NoteRow(
            note: note,
            onOpen: () => context.push('${NotesScreen.path}/${note.id}'),
          ),
        );
      },
    );
  }
}
