import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import 'package:app/core/api/request_cancel.dart';
import 'package:app/core/auth/auth_providers.dart' show sessionEpochProvider;
import 'package:app/features/notes/data/notes_repository.dart';
import 'package:app/features/notes/domain/note.dart';

/// The notes loaded so far, page by page (cursor pagination of the contract).
@immutable
final class NotesListState {
  const NotesListState({
    required this.items,
    required this.nextCursor,
    this.loadingMore = false,
    this.moreError,
  });

  final List<Note> items;
  final String? nextCursor;
  final bool loadingMore;

  /// The last request for the next page failed; the loaded notes stay shown.
  final Object? moreError;

  bool get hasMore => nextCursor != null;
}

/// List of the notes of one session ([sessionEpochProvider]): a new session
/// never sees the notes of another one, not even while its own load. Its reads
/// are cancelled when the list is no longer shown (rule tech-flutter.md).
final notesListProvider = AsyncNotifierProvider.autoDispose
    .family<NotesListNotifier, NotesListState, int>(NotesListNotifier.new);

final class NotesListNotifier extends AsyncNotifier<NotesListState> {
  NotesListNotifier(this.epoch);

  /// The session the notes belong to.
  final int epoch;

  /// Counts the loads of the list: a page asked for before a reload (after a
  /// save or a deletion) is dropped, so that it never brings back the notes
  /// the reload replaced.
  int _load = 0;

  @override
  Future<NotesListState> build() async {
    _load += 1;
    final page = await ref
        .watch(notesRepositoryProvider)
        .list(cancel: RequestCancel.of(ref));
    return NotesListState(items: page.items, nextCursor: page.nextCursor);
  }

  /// Loads the next page; one at a time.
  Future<void> loadMore() async {
    final current = state.value;
    final cursor = current?.nextCursor;
    if (current == null || cursor == null || current.loadingMore) return;
    final load = _load;
    final loading = NotesListState(
      items: current.items,
      nextCursor: cursor,
      loadingMore: true,
    );
    state = AsyncData(loading);
    bool stale() =>
        !ref.mounted || load != _load || !identical(state.value, loading);
    try {
      final page = await ref
          .read(notesRepositoryProvider)
          .list(cursor: cursor, cancel: RequestCancel.of(ref));
      if (stale()) return;
      state = AsyncData(
        NotesListState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } on Exception catch (error) {
      if (stale()) return;
      state = AsyncData(
        NotesListState(
          items: current.items,
          nextCursor: cursor,
          moreError: error,
        ),
      );
    }
  }
}

/// One note of one session, read by its identifier; an identifier that is not one is refused
/// before any request (MASVS-PLATFORM-1).
final noteProvider = FutureProvider.autoDispose
    .family<Note, ({int epoch, String id})>((ref, key) {
      if (!NoteRules.isNoteId(key.id)) throw const InvalidNoteId();
      return ref
          .watch(notesRepositoryProvider)
          .get(key.id, cancel: RequestCancel.of(ref));
    });

/// What the form is doing.
sealed class EditorState {
  const EditorState();
}

final class EditorIdle extends EditorState {
  const EditorIdle();
}

final class EditorInvalid extends EditorState {
  const EditorInvalid(this.problems);

  final Map<NoteField, NoteProblem> problems;
}

final class EditorSaving extends EditorState {
  const EditorSaving();
}

final class EditorDeleting extends EditorState {
  const EditorDeleting();
}

final class EditorFailed extends EditorState {
  const EditorFailed(this.error);

  final Object error;
}

/// The note was saved ([note]) or deleted (null).
final class EditorDone extends EditorState {
  const EditorDone(this.note);

  final Note? note;
}

/// Saves or deletes one note; one operation at a time, so that nothing typed
/// is lost. An operation keeps the editor alive until it ends: leaving the form
/// meanwhile does not stop the list from being read again. The key holds the session and the identifier of the note, null for
/// a new one.
final noteEditorProvider = NotifierProvider.autoDispose
    .family<NoteEditor, EditorState, ({int epoch, String? id})>(NoteEditor.new);

final class NoteEditor extends Notifier<EditorState> {
  NoteEditor(({int epoch, String? id}) key) : noteId = key.id;

  final String? noteId;

  @override
  EditorState build() => const EditorIdle();

  bool get busy => state is EditorSaving || state is EditorDeleting;

  Future<void> save(NoteDraft draft) async {
    if (busy) return;
    final problems = NoteRules.validate(draft);
    if (problems.isNotEmpty) {
      state = EditorInvalid(problems);
      return;
    }
    state = const EditorSaving();
    final repository = ref.read(notesRepositoryProvider);
    final id = noteId;
    final alive = ref.keepAlive();
    try {
      final note = id == null
          ? await repository.create(draft)
          : await repository.update(id, draft);
      if (!ref.mounted) return;
      ref.invalidate(notesListProvider);
      state = EditorDone(note);
    } on Exception catch (error) {
      if (ref.mounted) state = EditorFailed(error);
    } finally {
      alive.close();
    }
  }

  Future<void> delete() async {
    final id = noteId;
    if (busy || id == null) return;
    state = const EditorDeleting();
    final alive = ref.keepAlive();
    try {
      await ref.read(notesRepositoryProvider).delete(id);
      if (!ref.mounted) return;
      ref.invalidate(notesListProvider);
      state = const EditorDone(null);
    } on Exception catch (error) {
      if (ref.mounted) state = EditorFailed(error);
    } finally {
      alive.close();
    }
  }
}
