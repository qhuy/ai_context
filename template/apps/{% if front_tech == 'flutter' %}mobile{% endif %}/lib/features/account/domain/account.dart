import 'package:meta/meta.dart';

/// What the app shows of the account (PRV-1, minimal data): its creation date
/// and its roles. The identity at the provider (issuer, subject) is not shown.
@immutable
final class Account {
  const Account({required this.roles, required this.createdAt});

  final List<String> roles;
  final DateTime createdAt;
}
