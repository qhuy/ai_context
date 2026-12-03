import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:app/app/shell.dart';
import 'package:app/core/auth/auth_providers.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/features/account/presentation/profile_screen.dart';
import 'package:app/features/account/presentation/restoring_screen.dart';
import 'package:app/features/account/presentation/sign_in_screen.dart';
// example:begin
import 'package:app/features/notes/presentation/note_editor_screen.dart';
import 'package:app/features/notes/presentation/notes_screen.dart';

// example:end

/// Where a signed-in user lands.
const homePath = '/notes'; // example:replace '/profile'

/// Routes of the app: the public zone (sign-in) and the authenticated zone.
/// A screen is built only when its route is opened. The redirection serves
/// the comfort of use, never security: the back is the only judge (rule
/// stack-auth.md).
final routerProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(sessionProvider);
  final router = GoRouter(
    initialLocation: RestoringScreen.path,
    refreshListenable: session,
    redirect: (context, state) => redirectFor(session.status, state.uri.path),
    routes: [
      GoRoute(
        path: RestoringScreen.path,
        builder: (context, state) => const RestoringScreen(),
      ),
      GoRoute(
        path: SignInScreen.path,
        builder: (context, state) => const SignInScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          // example:begin
          GoRoute(
            path: NotesScreen.path,
            builder: (context, state) => const NotesScreen(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const NoteEditorScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    NoteEditorScreen(noteId: state.pathParameters['id']),
              ),
            ],
          ),
          // example:end
          GoRoute(
            path: ProfileScreen.path,
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// The route to show instead of [path], or null to stay.
@visibleForTesting
String? redirectFor(SessionStatus status, String path) {
  final public = path == SignInScreen.path;
  return switch (status) {
    SessionStatus.restoring =>
      path == RestoringScreen.path ? null : RestoringScreen.path,
    SessionStatus.signedOut => public ? null : SignInScreen.path,
    SessionStatus.signedIn =>
      public || path == RestoringScreen.path ? homePath : null,
  };
}
