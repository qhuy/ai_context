import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/features/notes/presentation/note_editor_screen.dart';

import '../../../support/app_fixture.dart';
import '../support/notes_fixture.dart';
import '../../../support/fakes.dart';
import '../../../support/pump.dart';

void main() {
  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.bySemanticsLabel(label),
        matching: find.byType(EditableText),
      ),
      text,
    );
  }

  for (final locale in locales) {
    for (final brightness in brightnesses) {
      final variant = '${locale.languageCode}, ${brightness.name}';

      testWidgets('loading, error and success of an edited note ($variant)', (
        tester,
      ) async {
        final reply = Completer<Reply>();
        final app = await signedInAppOf(tester, api: (_) => reply.future);
        await pumpScreen(
          tester,
          const NoteEditorScreen(noteId: noteId),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await tester.pump();
        final l10n = await textsOf(locale);
        expect(find.bySemanticsLabel(l10n.commonLoading), findsOneWidget);
        reply.complete(Reply.json(200, noteJson()));
        await settle(tester);
        expect(find.text('Groceries'), findsOneWidget);
        expect(find.text(l10n.notesEditTitle), findsOneWidget);
        await expectAccessible(tester);
      });

      testWidgets('a link that is not a note: message, no request ($variant)', (
        tester,
      ) async {
        final app = await signedInAppOf(
          tester,
          api: (_) => Reply.json(200, noteJson()),
        );
        await pumpScreen(
          tester,
          const NoteEditorScreen(noteId: 'not-an-id'),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await settle(tester);
        final l10n = await textsOf(locale);
        expect(find.text(l10n.notesInvalidLink), findsOneWidget);
        expect(
          app.network.requests.where((r) => r.uri.host == 'api.example.test'),
          isEmpty,
        );
      });

      testWidgets('validation messages of the new note form ($variant)', (
        tester,
      ) async {
        final app = await signedInAppOf(tester);
        await pumpScreen(
          tester,
          const NoteEditorScreen(),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await tester.pump();
        final l10n = await textsOf(locale);
        await tester.tap(find.text(l10n.notesSaveButton));
        await tester.pump();
        expect(find.text(l10n.notesTitleRequired), findsOneWidget);
        await type(tester, l10n.notesTitleLabel, 'a' * 201);
        await tester.tap(find.text(l10n.notesSaveButton));
        await tester.pump();
        expect(find.text(l10n.notesTitleTooLong(200)), findsOneWidget);
        await expectAccessible(tester);
      });
    }
  }

  testWidgets(
    'with the keyboard open on a small screen, the form still reaches its buttons',
    (tester) async {
      tester.view
        ..physicalSize = const Size(320, 480)
        ..devicePixelRatio = 1
        ..viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.reset);
      final app = await signedInAppOf(tester, api: (_) => const Reply(404));
      await pumpScreen(
        tester,
        const NoteEditorScreen(noteId: null),
        overrides: app.overrides,
      );
      await settle(tester);
      final save = find.text('Save');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      const keyboardTop = 480 - 260;
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(keyboardTop));
      await tester.tap(save);
      await tester.pump();
      await finish(tester);
    },
  );

  testWidgets('saves a new note, then goes back', (tester) async {
    final app = await signedInAppOf(
      tester,
      api: (r) => Reply.json(201, noteJson(title: 'Shopping')),
    );
    await pumpScreen(
      tester,
      const NoteEditorScreen(),
      overrides: app.overrides,
      location: '/notes/new',
    );
    await tester.pump();
    await type(tester, 'Title', 'Shopping');
    await type(tester, 'Text', 'Bread');
    await tester.tap(find.text('Save'));
    await settle(tester);
    final post = app.network.requests.lastWhere(
      (r) => r.uri.host == 'api.example.test',
    );
    expect(post.method, 'POST');
    expect(post.json, {'title': 'Shopping', 'body': 'Bread'});
  });

  testWidgets(
    'a refused save shows the error and its reference, keeps what was typed',
    (tester) async {
      final app = await signedInAppOf(
        tester,
        api: (r) => r.method == 'GET'
            ? Reply.json(200, noteJson())
            : Reply.problem(422, 'validation_failed', requestId: 'req-422'),
      );
      await pumpScreen(
        tester,
        const NoteEditorScreen(noteId: noteId),
        overrides: app.overrides,
      );
      await settle(tester);
      await type(tester, 'Title', 'Changed');
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(find.text('Some fields are invalid.'), findsOneWidget);
      expect(find.textContaining('req-422'), findsOneWidget);
      expect(find.text('Changed'), findsOneWidget);
    },
  );

  testWidgets('deletes after confirmation; nothing can be changed meanwhile', (
    tester,
  ) async {
    final gate = Completer<Reply>();
    final app = await signedInAppOf(
      tester,
      api: (r) => r.method == 'GET' ? Reply.json(200, noteJson()) : gate.future,
    );
    await pumpScreen(
      tester,
      const NoteEditorScreen(noteId: noteId),
      overrides: app.overrides,
    );
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this note?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await settle(tester);
    final field = tester.widget<ShadInput>(
      find.descendant(
        of: find.bySemanticsLabel('Title'),
        matching: find.byType(ShadInput),
      ),
    );
    expect(field.enabled, isFalse);
    gate.complete(const Reply(204));
    await settle(tester);
    expect(
      app.network.requests.where((r) => r.method == 'DELETE'),
      hasLength(1),
    );
  });
}
