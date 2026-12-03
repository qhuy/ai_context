import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/app/theme/app_theme.dart';
import 'package:app/l10n/app_localizations.dart';

/// Every combination of language and theme a screen is tested in (UX-1).
const locales = [Locale('en'), Locale('fr')];
const brightnesses = [Brightness.light, Brightness.dark];

/// Shows [screen] alone at `/`, in [locale] and [brightness], with the
/// providers given; other routes show their path, for navigation checks.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
  String location = '/',
}) async {
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(path: location, builder: (context, state) => screen),
      GoRoute(
        path: '/:rest(.*)',
        builder: (context, state) => Text('route ${state.uri.path}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      retry: (_, _) => null,
      child: ShadApp.router(
        routerConfig: router,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
}

/// Texts of [locale], to look for what a screen shows.
Future<AppLocalizations> textsOf(Locale locale) =>
    AppLocalizations.delegate.load(locale);

/// Accessibility guidelines of the platforms (UX-2): touch targets of iOS and
/// Android, labelled targets, text contrast.
Future<void> expectAccessible(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  handle.dispose();
}

/// Lets requests and animations of the screen progress: a few steps of the
/// simulated clock (an infinite progress mark never settles).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Ends a widget test: the tree is removed, then the bounded waits of the
/// session (keychain, revocation, requests) run out.
Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 31));
}

/// Taps [finder] and lets what it starts run in real time (requests through
/// several layers), then updates the screen.
Future<void> tapAndWait(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await settle(tester);
}
