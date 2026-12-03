import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/features/notes/domain/note.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/primitives/tokens.dart';

/// One note of the list: a shadcn_ui button announced with the title and the
/// date of the note, at least 48 points high; the accessibility services open
/// it by their own action, the inner button being hidden from them.
class NoteRow extends StatelessWidget {
  const NoteRow({required this.note, required this.onOpen, super.key});

  final Note note;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = ShadTheme.of(context);
    final updated = l10n.notesUpdatedAt(note.updatedAt.toLocal());
    return Semantics(
      button: true,
      label: '${l10n.notesUntitled} ${note.title}, $updated',
      excludeSemantics: true,
      onTap: onOpen,
      child: ShadButton.outline(
        onPressed: onOpen,
        width: double.infinity,
        height: Space.tapTarget + Space.md,
        mainAxisAlignment: MainAxisAlignment.start,
        child: Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                note.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.large,
              ),
              Text(updated, style: theme.textTheme.muted),
            ],
          ),
        ),
      ),
    );
  }
}
