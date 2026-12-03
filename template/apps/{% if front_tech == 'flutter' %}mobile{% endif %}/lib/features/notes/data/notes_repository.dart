import 'package:api_client/api_client.dart' as api;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/api/api_providers.dart';
import 'package:app/core/api/request_cancel.dart';
import 'package:app/features/notes/domain/note.dart';

/// Notes through the generated client; its objects never leave this file.
final class NotesRepository {
  const NotesRepository(this._client);

  final api.ApiClient _client;

  static const int pageSize = 20;

  api.NotesApi get _notes => _client.getNotesApi();

  /// A page of notes; [cancel] stops the request when its reader goes away.
  Future<NotePage> list({String? cursor, RequestCancel? cancel}) async {
    final page = await apiData(
      _notes.listNotes(
        cursor: cursor,
        limit: pageSize,
        cancelToken: cancel?.token,
      ),
    );
    return NotePage(
      items: page.items.map(_toNote).toList(growable: false),
      nextCursor: page.nextCursor,
    );
  }

  Future<Note> get(String id, {RequestCancel? cancel}) async => _toNote(
    await apiData(_notes.getNote(id: id, cancelToken: cancel?.token)),
  );

  Future<Note> create(NoteDraft draft) async => _toNote(
    await apiData(
      _notes.createNote(
        noteCreate: api.NoteCreate(
          (b) => b
            ..title = draft.title.trim()
            ..body = draft.body,
        ),
      ),
    ),
  );

  Future<Note> update(String id, NoteDraft draft) async => _toNote(
    await apiData(
      _notes.updateNote(
        id: id,
        noteUpdate: api.NoteUpdate(
          (b) => b
            ..title = draft.title.trim()
            ..body = draft.body,
        ),
      ),
    ),
  );

  Future<void> delete(String id) => apiDone(_notes.deleteNote(id: id));

  static Note _toNote(api.Note note) => Note(
    id: note.id,
    title: note.title,
    body: note.body,
    updatedAt: note.updatedAt,
  );
}

final notesRepositoryProvider = Provider<NotesRepository>(
  (ref) => NotesRepository(ref.watch(apiClientProvider)),
);
