import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/app/router.dart';
import 'package:app/app/theme/app_theme.dart';
import 'package:app/l10n/app_localizations.dart';

/// The application: shadcn_ui themes (light and dark, following the system),
/// French and English texts, the router.
class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShadApp.router(
    routerConfig: ref.watch(routerProvider),
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    onGenerateTitle: (context) => AppLocalizations.of(context).commonAppTitle,
  );
}
