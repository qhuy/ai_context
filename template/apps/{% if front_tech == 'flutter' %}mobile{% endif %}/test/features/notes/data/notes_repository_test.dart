import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/features/notes/data/notes_repository.dart';
import 'package:app/features/notes/domain/note.dart';

import '../../../support/app_fixture.dart';
import '../support/notes_fixture.dart';
import '../../../support/fakes.dart';

void main() {
  Future<(NotesRepository, FakeNetwork)> repository(Handler api) async {
    final app = await signedInApp(api: api);
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    return (container.read(notesRepositoryProvider), app.network);
  }

  List<SentRequest> sent(FakeNetwork n) =>
      n.requests.where((r) => r.uri.host == 'api.example.test').toList();

  test('lists a page through the generated client, then the next one by its cursor', () async {
    final (repo, network) = await repository(
      (r) => Reply.json(
        200,
        pageJson([
          noteJson(),
        ], r.uri.queryParameters['cursor'] == null ? 'c2' : null),
      ),
    );
    final first = await repo.list();
    expect(first.items.single.title, 'Groceries');
    expect(first.nextCursor, 'c2');
    final second = await repo.list(cursor: 'c2');
    expect(second.nextCursor, isNull);
    expect(sent(network).last.uri.queryParameters, {
      'cursor': 'c2',
      'limit': '20',
    });
  });

  test('creates, reads, updates and deletes a note', () async {
    final (repo, network) = await repository(
      (r) => switch (r.method) {
        'POST' => Reply.json(201, noteJson(title: 'New')),
        'PATCH' => Reply.json(200, noteJson(title: 'Changed')),
        'DELETE' => const Reply(204),
        _ => Reply.json(200, noteJson()),
      },
    );
    expect(
      (await repo.create(const NoteDraft(title: ' New ', body: 'x'))).title,
      'New',
    );
    expect(sent(network).last.json, {'title': 'New', 'body': 'x'});
    expect((await repo.get(noteId)).id, noteId);
    expect(
      (await repo.update(
        noteId,
        const NoteDraft(title: 'Changed', body: ''),
      )).title,
      'Changed',
    );
    expect(sent(network).last.uri.path, '/v1/notes/$noteId');
    await repo.delete(noteId);
    expect(sent(network).last.method, 'DELETE');
  });

  test(
    'an error answer becomes an ApiError with its code and request id',
    () async {
      final (repo, _) = await repository(
        (_) => Reply.problem(404, 'not_found', requestId: 'req-404'),
      );
      await expectLater(
        repo.get(noteId),
        throwsA(
          isA<ApiError>()
              .having((e) => e.code, 'code', ApiErrorCode.notFound)
              .having((e) => e.requestId, 'request', 'req-404'),
        ),
      );
    },
  );
}
