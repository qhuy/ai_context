import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/primitives/busy_mark.dart';
import 'package:app/ui/primitives/tokens.dart';

/// Shown while the session kept on the device is read.
class RestoringScreen extends StatelessWidget {
  const RestoringScreen({super.key});

  static const path = '/';

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: ShadTheme.of(context).colorScheme.background,
    child: Center(
      child: BusyMark(
        label: AppLocalizations.of(context).accountRestoring,
        size: Space.xl,
      ),
    ),
  );
}
