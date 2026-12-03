import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/ui/common/message_panel.dart';
import 'package:app/ui/common/state_view.dart';
import 'package:app/ui/partials/app_page.dart';
import 'package:app/ui/primitives/app_button.dart';
import 'package:app/ui/primitives/app_text_field.dart';
import 'package:app/ui/primitives/busy_mark.dart';

import '../support/pump.dart';

void main() {
  for (final variant in AppButtonVariant.values) {
    testWidgets(
      'AppButton ${variant.name}: a button of at least 48 points, named by its label',
      (tester) async {
        var pressed = 0;
        await pumpScreen(
          tester,
          Center(
            child: AppButton(
              label: 'Go',
              variant: variant,
              onPressed: () => pressed += 1,
            ),
          ),
        );
        await tester.pump();
        final size = tester.getSize(find.byType(AppButton));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
        await tester.tap(find.text('Go'));
        expect(pressed, 1);
        await expectAccessible(tester);
      },
    );
  }

  testWidgets('AppButton busy: disabled, with a progress mark', (tester) async {
    var pressed = 0;
    await pumpScreen(
      tester,
      Center(
        child: AppButton(
          label: 'Go',
          busy: true,
          onPressed: () => pressed += 1,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Go'), warnIfMissed: false);
    expect(pressed, 0);
    expect(find.byType(BusyMark), findsOneWidget);
    await finish(tester);
  });

  testWidgets('AppTextField: announced with its label, error under it', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpScreen(
      tester,
      AppTextField(
        label: 'Title',
        controller: controller,
        error: 'Enter a title.',
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('Title'), findsOneWidget);
    expect(find.text('Enter a title.'), findsOneWidget);
    expect(
      tester.getSize(find.bySemanticsLabel('Title')).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('MessagePanel: message, detail, support reference, action', (
    tester,
  ) async {
    var acted = false;
    await pumpScreen(
      tester,
      MessagePanel(
        message: 'Failed',
        detail: 'Why',
        reference: 'req-1',
        isError: true,
        actionLabel: 'Retry',
        onAction: () => acted = true,
      ),
    );
    await tester.pump();
    expect(find.text('Failed'), findsOneWidget);
    expect(find.textContaining('req-1'), findsOneWidget);
    expect(find.textContaining('Why'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(acted, isTrue);
  });

  testWidgets('StateView: loading, error, empty and success', (tester) async {
    Widget view(AsyncValue<List<int>> value) => StateView<List<int>>(
      value: value,
      isEmpty: (v) => v.isEmpty,
      emptyText: 'Nothing',
      errorText: (_) => (message: 'Broken', reference: 'req-2'),
      onRetry: () {},
      data: (v) => Text('${v.length} items'),
    );
    await pumpScreen(tester, view(const AsyncLoading()));
    await tester.pump();
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    await pumpScreen(
      tester,
      view(AsyncError(Exception('x'), StackTrace.empty)),
    );
    await tester.pump();
    expect(find.text('Broken'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await pumpScreen(tester, view(const AsyncData([])));
    await tester.pump();
    expect(find.text('Nothing'), findsOneWidget);
    await pumpScreen(tester, view(const AsyncData([1, 2])));
    await tester.pump();
    expect(find.text('2 items'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('AppPage: the title is a header, actions shown', (tester) async {
    await pumpScreen(
      tester,
      const AppPage(title: 'Page', actions: [Text('Act')], body: Text('Body')),
    );
    await tester.pump();
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.text('Page')).flagsCollection.isHeader,
      isTrue,
    );
    expect(find.text('Act'), findsOneWidget);
    handle.dispose();
  });
}
