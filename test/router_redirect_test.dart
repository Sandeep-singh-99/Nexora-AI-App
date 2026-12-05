import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora_ai_app/app/router/app_router.dart';
import 'package:nexora_ai_app/domain/entities/user_entity.dart';
import 'package:nexora_ai_app/domain/repositories/auth_repository.dart';
import 'package:nexora_ai_app/presentation/blocs/auth/auth_bloc.dart';
import 'package:nexora_ai_app/presentation/blocs/auth/auth_event.dart';

class FakeAuthRepository implements AuthRepository {
  bool authenticated = false;
  UserEntity? currentUser;

  @override
  Future<bool> isAuthenticated() async => authenticated;

  @override
  Future<UserEntity?> getCurrentUser() async => currentUser;

  @override
  Future<UserEntity> login(
      {required String email, required String password}) async {
    authenticated = true;
    return const UserEntity(
        id: '1', email: 'test@nexora.ai', username: 'tester');
  }

  @override
  Future<UserEntity> register(
      {required String email,
      required String username,
      required String password}) async {
    authenticated = true;
    return const UserEntity(
        id: '1', email: 'test@nexora.ai', username: 'tester');
  }

  @override
  Future<void> logout() async {
    authenticated = false;
    currentUser = null;
  }

  @override
  Future<void> forgotPassword(String email) async {}

  @override
  Future<void> resetPassword(
      {required String token, required String newPassword}) async {}
}

class _PendingAuthRepository extends FakeAuthRepository {
  final sessionCheck = Completer<bool>();

  @override
  Future<bool> isAuthenticated() => sessionCheck.future;
}

void main() {
  testWidgets('signed-out startup opens login and leaves registration public',
      (tester) async {
    final appRouter = await _openRouter(tester, FakeAuthRepository());
    expect(await _resolvePath(tester, appRouter), '/login');

    appRouter.router.go('/register');
    expect(await _resolvePath(tester, appRouter), '/register');
  });

  testWidgets(
      'a chat deep link waits for the session check before redirecting to login',
      (tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue = '/chat';
    addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    final repo = _PendingAuthRepository();
    final appRouter = await _openRouter(tester, repo);
    String? path;
    final redirect =
        _resolvePath(tester, appRouter).then((value) => path = value);
    await tester.pump();
    expect(path, isNull);

    repo.sessionCheck.complete(false);
    expect(await redirect, '/login');
  });

  testWidgets('a restored session redirects to chat on startup',
      (tester) async {
    final repo = FakeAuthRepository()
      ..authenticated = true
      ..currentUser = const UserEntity(
          id: '1', email: 'test@nexora.ai', username: 'tester');
    final appRouter = await _openRouter(tester, repo);
    expect(await _resolvePath(tester, appRouter), '/chat');
  });
}

Future<AppRouter> _openRouter(
    WidgetTester tester, FakeAuthRepository repo) async {
  final authBloc = AuthBloc(repo)..add(AuthCheckRequested());
  final appRouter = AppRouter(authBloc);
  addTearDown(authBloc.close);
  addTearDown(appRouter.dispose);
  addTearDown(appRouter.router.dispose);

  await tester.pumpWidget(const SizedBox.shrink());
  return appRouter;
}

Future<String> _resolvePath(WidgetTester tester, AppRouter appRouter) async {
  final router = appRouter.router;
  final matches =
      await router.routeInformationParser.parseRouteInformationWithDependencies(
    router.routeInformationProvider.value,
    tester.element(find.byType(SizedBox)),
  );
  return matches.uri.path;
}
