import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/message_panel.dart';
import 'package:app/ui/primitives/busy_mark.dart';
import 'package:app/ui/primitives/tokens.dart';

/// The four states of a screen that shows data (UX-1): loading, error, empty
/// and success. The screen gives the texts; this widget never reads a session
/// nor calls the network.
class StateView<T> extends StatelessWidget {
  const StateView({
    required this.value,
    required this.data,
    required this.errorText,
    this.isEmpty,
    this.emptyText,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.onRetry,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;

  /// Text and support reference of an error, given by the screen.
  final ({String message, String? reference}) Function(Object error) errorText;
  final bool Function(T data)? isEmpty;
  final String? emptyText;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (value) {
      AsyncData(:final value) when isEmpty?.call(value) ?? false => Padding(
        padding: const EdgeInsets.all(Space.md),
        child: MessagePanel(
          message: emptyText ?? '',
          actionLabel: emptyActionLabel,
          onAction: onEmptyAction,
        ),
      ),
      AsyncData(:final value) => data(value),
      AsyncError(:final error) => Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Builder(
          builder: (context) {
            final text = errorText(error);
            return MessagePanel(
              message: text.message,
              reference: text.reference,
              actionLabel: onRetry == null ? null : l10n.commonRetry,
              onAction: onRetry,
              isError: true,
            );
          },
        ),
      ),
      _ => Center(
        child: BusyMark(label: l10n.commonLoading, size: Space.lg),
      ),
    };
  }
}
