import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/auth/auth_providers.dart';
import 'package:app/features/notes/application/notes_providers.dart';
import 'package:app/features/notes/domain/note.dart';

import '../../../support/app_fixture.dart';
import '../support/notes_fixture.dart';
import '../../../support/fakes.dart';

void main() {
  test('loads the first page, then the next one on demand', () async {
    final app = await signedInApp(
      api: (r) => r.uri.queryParameters['cursor'] == null
          ? Reply.json(200, pageJson([noteJson()], 'c2'))
          : Reply.json(
              200,
              pageJson([
                noteJson(
                  id: '1b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f',
                  title: 'B',
                ),
              ]),
            ),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final sub = container.listen(notesListProvider(0), (_, _) {});
    addTearDown(sub.close);
    final first = await container.read(notesListProvider(0).future);
    expect(first.items, hasLength(1));
    expect(first.hasMore, isTrue);
    await container.read(notesListProvider(0).notifier).loadMore();
    final after = container.read(notesListProvider(0)).value!;
    expect(after.items.map((n) => n.title), ['Groceries', 'B']);
    expect(after.hasMore, isFalse);
  });

  test('a failed next page keeps the notes loaded and tells it', () async {
    var calls = 0;
    final app = await signedInApp(
      api: (_) => (calls += 1) == 1
          ? Reply.json(200, pageJson([noteJson()], 'c2'))
          : Reply.problem(503, 'unavailable'),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final sub = container.listen(notesListProvider(0), (_, _) {});
    addTearDown(sub.close);
    await container.read(notesListProvider(0).future);
    await container.read(notesListProvider(0).notifier).loadMore();
    final state = container.read(notesListProvider(0)).value!;
    expect(state.items, hasLength(1));
    expect(state.moreError, isA<ApiError>());
  });

  test('a next page that arrives after a reload never brings back the replaced notes', () async {
    const otherId = '1b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f';
    final heldPage = Completer<Reply>();
    var deleted = false;
    final app = await signedInApp(
      api: (r) {
        if (r.method == 'DELETE') {
          deleted = true;
          return const Reply(204);
        }
        if (r.uri.queryParameters['cursor'] != null) return heldPage.future;
        return deleted
            ? Reply.json(200, pageJson([noteJson(id: otherId, title: 'B')]))
            : Reply.json(
                200,
                pageJson([noteJson(), noteJson(id: otherId, title: 'B')], 'c2'),
              );
      },
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final list = notesListProvider(0);
    final sub = container.listen(list, (_, _) {});
    addTearDown(sub.close);
    await container.read(list.future);
    final more = container.read(list.notifier).loadMore();
    final editor = noteEditorProvider((epoch: 0, id: noteId));
    final editorSub = container.listen(editor, (_, _) {});
    addTearDown(editorSub.close);
    await container.read(editor.notifier).delete();
    final fresh = await container.read(list.future);
    expect(fresh.items.map((n) => n.title), ['B']);
    heldPage.complete(
      Reply.json(200, pageJson([noteJson(title: 'Groceries, old page')])),
    );
    await more;
    final after = container.read(list).value!;
    expect(after.items.map((n) => n.title), ['B']);
    expect(after.loadingMore, isFalse);
  });

  for (final deleting in [false, true]) {
    test(
      'leaving the form during ${deleting ? 'a deletion' : 'a save'} still refreshes the list',
      () async {
        final held = Completer<Reply>();
        var done = false;
        final app = await signedInApp(
          api: (r) {
            if (r.method == 'PATCH' || r.method == 'DELETE') {
              return held.future.then((reply) {
                done = true;
                return reply;
              });
            }
            if (!done) return Reply.json(200, pageJson([noteJson()]));
            return Reply.json(
              200,
              pageJson(deleting ? [] : [noteJson(title: 'Groceries, changed')]),
            );
          },
        );
        final container = containerOf(app.overrides);
        addTearDown(container.dispose);
        final list = notesListProvider(0);
        final sub = container.listen(list, (_, _) {});
        addTearDown(sub.close);
        await container.read(list.future);
        final editor = noteEditorProvider((epoch: 0, id: noteId));
        final editorSub = container.listen(editor, (_, _) {});
        final operation = deleting
            ? container.read(editor.notifier).delete()
            : container
                  .read(editor.notifier)
                  .save(
                    const NoteDraft(title: 'Groceries, changed', body: 'Milk'),
                  );
        editorSub.close();
        await Future<void>.delayed(Duration.zero);
        held.complete(
          deleting
              ? const Reply(204)
              : Reply.json(200, noteJson(title: 'Groceries, changed')),
        );
        await operation;
        final after = await container.read(list.future);
        expect(
          after.items.map((n) => n.title),
          deleting ? isEmpty : ['Groceries, changed'],
        );
      },
    );
  }

  test(
    'leaving the screen cancels the reads it started (rule tech-flutter.md)',
    () async {
      final held = Completer<Reply>();
      final app = await signedInApp(api: (_) => held.future);
      final container = containerOf(app.overrides);
      addTearDown(container.dispose);
      final list = container.listen(notesListProvider(0), (_, _) {});
      final note = container.listen(
        noteProvider((epoch: 0, id: noteId)),
        (_, _) {},
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        app.network.requests.where((r) => r.uri.path.startsWith('/v1/notes')),
        hasLength(2),
      );
      list.close();
      note.close();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(app.network.cancelled.map((u) => u.path).toSet(), {
        '/v1/notes',
        '/v1/notes/$noteId',
      });
      held.complete(Reply.json(200, pageJson([])));
    },
  );

  test('the cached notes are dropped at the end of the session', () async {
    final app = await signedInApp(
      api: (_) => Reply.json(200, pageJson([noteJson()])),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final epoch = container.read(sessionEpochProvider);
    final sub = container.listen(notesListProvider(epoch), (_, _) {});
    await container.read(notesListProvider(epoch).future);
    await app.session.signOut();
    final next = container.read(sessionEpochProvider);
    expect(next, greaterThan(epoch));
    final again = container.listen(notesListProvider(next), (_, _) {});
    addTearDown(again.close);
    expect(container.read(notesListProvider(next)).value, isNull);
    sub.close();
    await pumpEventQueue();
    // Once no screen listens, the cache of the ended session is gone: read
    // again, it starts empty.
    expect(container.read(notesListProvider(epoch)).value, isNull);
  });

  test('refuses a route parameter that is not a note identifier, before any request', () async {
    final app = await signedInApp(api: (_) => Reply.json(200, noteJson()));
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final sub = container.listen(
      noteProvider((epoch: 0, id: '../v1/me')),
      (_, _) {},
    );
    addTearDown(sub.close);
    await expectLater(
      container.read(noteProvider((epoch: 0, id: '../v1/me')).future),
      throwsA(isA<InvalidNoteId>()),
    );
    expect(
      app.network.requests.where((r) => r.uri.host == 'api.example.test'),
      isEmpty,
    );
  });

  test('the editor validates, saves, and refreshes the list', () async {
    final app = await signedInApp(
      api: (r) => r.method == 'POST'
          ? Reply.json(201, noteJson(title: 'New'))
          : Reply.json(200, pageJson([])),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final provider = noteEditorProvider((epoch: 0, id: null));
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    final editor = container.read(provider.notifier);
    await editor.save(const NoteDraft(title: '', body: ''));
    expect(container.read(provider), isA<EditorInvalid>());
    expect(
      app.network.requests.where(
        (r) => r.method == 'POST' && r.uri.host == 'api.example.test',
      ),
      isEmpty,
    );
    await editor.save(const NoteDraft(title: 'New', body: ''));
    expect(
      container.read(provider),
      isA<EditorDone>().having((d) => d.note?.title, 'title', 'New'),
    );
  });

  test(
    'one operation at a time: a second save while saving is ignored',
    () async {
      final gate = Completer<void>();
      final app = await signedInApp(
        api: (r) async {
          await gate.future;
          return Reply.json(200, noteJson());
        },
      );
      final container = containerOf(app.overrides);
      addTearDown(container.dispose);
      final provider = noteEditorProvider((epoch: 0, id: noteId));
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      final editor = container.read(provider.notifier);
      final first = editor.save(const NoteDraft(title: 'A', body: ''));
      await pumpEventQueue();
      expect(container.read(provider), isA<EditorSaving>());
      await editor.save(const NoteDraft(title: 'B', body: ''));
      await editor.delete();
      gate.complete();
      await first;
      expect(
        app.network.requests.where(
          (r) => r.method == 'PATCH' || r.method == 'DELETE',
        ),
        hasLength(1),
      );
    },
  );

  test(
    'a failed save or delete keeps what was typed and tells the error',
    () async {
      final app = await signedInApp(
        api: (_) => Reply.problem(422, 'validation_failed'),
      );
      final container = containerOf(app.overrides);
      addTearDown(container.dispose);
      final provider = noteEditorProvider((epoch: 0, id: noteId));
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      await container
          .read(provider.notifier)
          .save(const NoteDraft(title: 'A', body: ''));
      expect(container.read(provider), isA<EditorFailed>());
      await container.read(provider.notifier).delete();
      expect(container.read(provider), isA<EditorFailed>());
    },
  );

  test('deletes a note, then the list is read again', () async {
    final app = await signedInApp(
      api: (r) => r.method == 'DELETE'
          ? const Reply(204)
          : Reply.json(200, pageJson([])),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final provider = noteEditorProvider((epoch: 0, id: noteId));
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await container.read(provider.notifier).delete();
    expect(
      container.read(provider),
      isA<EditorDone>().having((d) => d.note, 'note', isNull),
    );
  });
}
