import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/di/injection.dart';
import '../../presentation/blocs/auth/auth_bloc.dart';
import '../../presentation/blocs/auth/auth_state.dart';
import '../../presentation/blocs/documents/document_bloc.dart';
import '../../presentation/screens/auth/login_screen.dart';
import '../../presentation/screens/auth/register_screen.dart';
import '../../presentation/screens/chat/main_chat_screen.dart';
import '../../presentation/screens/documents/documents_screen.dart';
import '../../presentation/screens/memory/memory_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';

/// Bridges Stream from AuthBloc to a ChangeNotifier for GoRouter's refreshListenable
class GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _subscription;

  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen(
      (dynamic _) => notifyListeners(),
    );
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

class AppRouter {
  final AuthBloc _authBloc;
  late final GoRouterRefreshStream _refreshStream;

  AppRouter(this._authBloc) {
    _refreshStream = GoRouterRefreshStream(_authBloc.stream);
  }

  void dispose() {
    _refreshStream.dispose();
  }

  late final GoRouter router = GoRouter(
    initialLocation: '/login',
    refreshListenable: _refreshStream,
    redirect: (BuildContext context, GoRouterState state) async {
      final isAuthRoute = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';
      var authState = _authBloc.state;
      if (isAuthRoute) {
        return authState is Authenticated ? '/chat' : null;
      }

      // Wait for the session check so signed-in users keep their deep link.
      if (authState is AuthInitial || authState is AuthLoading) {
        authState = await _authBloc.stream.firstWhere(
          (state) => state is! AuthInitial && state is! AuthLoading,
          orElse: Unauthenticated.new,
        );
      }
      return authState is Authenticated ? null : '/login';
    },
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/chat',
        name: 'chat',
        builder: (context, state) => const MainChatScreen(),
      ),
      GoRoute(
        path: '/documents',
        name: 'documents',
        builder: (context, state) => BlocProvider(
          create: (_) => sl<DocumentBloc>(),
          child: const DocumentsScreen(),
        ),
      ),
      GoRoute(
        path: '/memory',
        name: 'memory',
        builder: (context, state) => const MemoryScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
}
