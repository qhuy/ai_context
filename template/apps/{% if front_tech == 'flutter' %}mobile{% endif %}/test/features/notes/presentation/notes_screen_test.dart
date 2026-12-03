import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/features/notes/presentation/notes_screen.dart';

import '../../../support/app_fixture.dart';
import '../support/notes_fixture.dart';
import '../../../support/fakes.dart';
import '../../../support/pump.dart';

void main() {
  for (final locale in locales) {
    for (final brightness in brightnesses) {
      final variant = '${locale.languageCode}, ${brightness.name}';

      testWidgets('loading state ($variant)', (tester) async {
        final reply = Completer<Reply>();
        final app = await signedInAppOf(tester, api: (_) => reply.future);
        await pumpScreen(
          tester,
          const NotesScreen(),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await tester.pump();
        final l10n = await textsOf(locale);
        expect(find.bySemanticsLabel(l10n.commonLoading), findsOneWidget);
        reply.complete(Reply.json(200, pageJson([])));
        await settle(tester);
      });

      testWidgets('error state with the support reference ($variant)', (
        tester,
      ) async {
        final app = await signedInAppOf(
          tester,
          api: (_) => Reply.problem(503, 'unavailable', requestId: 'req-503'),
        );
        await pumpScreen(
          tester,
          const NotesScreen(),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await settle(tester);
        final l10n = await textsOf(locale);
        expect(find.text(l10n.commonErrorUnavailable), findsOneWidget);
        expect(find.textContaining('req-503'), findsOneWidget);
        expect(find.text(l10n.commonRetry), findsOneWidget);
        await expectAccessible(tester);
      });

      testWidgets('empty state ($variant)', (tester) async {
        final app = await signedInAppOf(
          tester,
          api: (_) => Reply.json(200, pageJson([])),
        );
        await pumpScreen(
          tester,
          const NotesScreen(),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await settle(tester);
        final l10n = await textsOf(locale);
        expect(find.text(l10n.notesEmpty), findsOneWidget);
        expect(find.text(l10n.notesNewButton), findsNWidgets(2));
        await expectAccessible(tester);
      });

      testWidgets('success state, virtualised list ($variant)', (tester) async {
        final app = await signedInAppOf(
          tester,
          api: (_) => Reply.json(200, pageJson([noteJson()], 'next')),
        );
        await pumpScreen(
          tester,
          const NotesScreen(),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await settle(tester);
        final l10n = await textsOf(locale);
        expect(find.text('Groceries'), findsOneWidget);
        expect(find.text(l10n.notesLoadMore), findsOneWidget);
        expect(find.byType(SliverList), findsOneWidget);
        await expectAccessible(tester);
      });
    }
  }

  testWidgets('a note row is a button named by its title and date (UX-2)', (
    tester,
  ) async {
    final app = await signedInAppOf(
      tester,
      api: (_) => Reply.json(200, pageJson([noteJson()])),
    );
    await pumpScreen(tester, const NotesScreen(), overrides: app.overrides);
    await settle(tester);
    final handle = tester.ensureSemantics();
    final row = tester.getSemantics(
      find.bySemanticsLabel(RegExp('^Note Groceries, Updated')),
    );
    expect(row.flagsCollection.isButton, isTrue);
    expect(
      tester.getSize(find.bySemanticsLabel(RegExp('^Note Groceries'))).height,
      greaterThanOrEqualTo(48),
    );
    handle.dispose();
  });

  testWidgets('opens a note, and the creation form', (tester) async {
    final app = await signedInAppOf(
      tester,
      api: (_) => Reply.json(200, pageJson([noteJson()])),
    );
    await pumpScreen(
      tester,
      const NotesScreen(),
      overrides: app.overrides,
      location: '/notes',
    );
    await settle(tester);
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    expect(find.text('route /notes/$noteId'), findsOneWidget);
  });

  testWidgets(
    'a note row opens by the action of the accessibility services (UX-2)',
    (tester) async {
      final app = await signedInAppOf(
        tester,
        api: (_) => Reply.json(200, pageJson([noteJson()])),
      );
      await pumpScreen(
        tester,
        const NotesScreen(),
        overrides: app.overrides,
        location: '/notes',
      );
      await settle(tester);
      final handle = tester.ensureSemantics();
      final row = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Note Groceries, Updated')),
      );
      expect(row.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      tester.semantics.tap(
        find.semantics.byLabel(RegExp('^Note Groceries, Updated')),
      );
      await tester.pumpAndSettle();
      expect(find.text('route /notes/$noteId'), findsOneWidget);
      handle.dispose();
    },
  );

  testWidgets('loads the next page, and offers to retry when it fails', (
    tester,
  ) async {
    var calls = 0;
    final app = await signedInAppOf(
      tester,
      api: (r) => switch (calls += 1) {
        1 => Reply.json(200, pageJson([noteJson()], 'c2')),
        2 => Reply.problem(503, 'unavailable', requestId: 'req-more'),
        _ => Reply.json(
          200,
          pageJson([
            noteJson(
              id: '1b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f',
              title: 'Second',
            ),
          ]),
        ),
      },
    );
    await pumpScreen(tester, const NotesScreen(), overrides: app.overrides);
    await settle(tester);
    final l10n = await textsOf(const Locale('en'));
    await tester.tap(find.text(l10n.notesLoadMore));
    await settle(tester);
    expect(find.textContaining('req-more'), findsOneWidget);
    await tester.tap(find.text(l10n.commonRetry));
    await settle(tester);
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
  });

  testWidgets('a failed list is read again on demand', (tester) async {
    var calls = 0;
    final app = await signedInAppOf(
      tester,
      api: (_) => (calls += 1) == 1
          ? Reply.problem(500, 'internal_error')
          : Reply.json(200, pageJson([noteJson()])),
    );
    await pumpScreen(tester, const NotesScreen(), overrides: app.overrides);
    await settle(tester);
    await tester.tap(
      find.text((await textsOf(const Locale('en'))).commonRetry),
    );
    await settle(tester);
    expect(find.text('Groceries'), findsOneWidget);
  });
}
