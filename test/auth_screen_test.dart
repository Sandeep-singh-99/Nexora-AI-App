import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexora_ai_app/app/theme/app_theme.dart';
import 'package:nexora_ai_app/domain/entities/user_entity.dart';
import 'package:nexora_ai_app/presentation/blocs/auth/auth_bloc.dart';
import 'package:nexora_ai_app/presentation/screens/auth/login_screen.dart';
import 'package:nexora_ai_app/presentation/screens/auth/register_screen.dart';

import 'router_redirect_test.dart' show FakeAuthRepository;

class _RecordingAuthRepository extends FakeAuthRepository {
  bool rejectLogin = false;
  String? resetEmail;

  @override
  Future<UserEntity> login({
    required String email,
    required String password,
  }) {
    if (rejectLogin) throw Exception('Check your sign-in details');
    return super.login(email: email, password: password);
  }

  @override
  Future<void> forgotPassword(String email) async {
    resetEmail = email;
  }
}

void main() {
  testWidgets('phone sign-in supports visibility, errors, and recovery', (
    tester,
  ) async {
    final repo = _RecordingAuthRepository()..rejectLogin = true;
    await _openAuth(tester, repo, size: const Size(375, 667));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'you@example.com');
    await tester.enterText(fields.at(1), 'password123');
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Check your sign-in details'), findsOneWidget);

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextFormField)),
      'you@example.com',
    );
    await tester.tap(find.text('Send Link'));
    await tester.pumpAndSettle();
    expect(repo.resetEmail, 'you@example.com');
    expect(dialog, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact signup scrolls with large text and the keyboard', (
    tester,
  ) async {
    await _openAuth(
      tester,
      _RecordingAuthRepository(),
      size: const Size(375, 540),
      textScale: 2,
      keyboardHeight: 200,
    );
    final scrollView = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    final switchPage = find.text('Create an account');
    await tester.scrollUntilVisible(switchPage, 160, scrollable: scrollView);
    await tester.tap(switchPage);
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.scrollUntilVisible(submit, 160, scrollable: scrollView);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Confirm your password'), findsOneWidget);

    tester.view.physicalSize = const Size(667, 375);
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(submit, 160, scrollable: scrollView);
    expect(submit.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide dark signup validates confirmation and submits', (
    tester,
  ) async {
    await _openAuth(
      tester,
      _RecordingAuthRepository(),
      size: const Size(1200, 780),
      dark: true,
    );
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Make room for\nyour next idea.'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'tester');
    await tester.enterText(fields.at(1), 'you@example.com');
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'mismatch');
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);

    await tester.enterText(fields.at(3), 'password123');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Chat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openAuth(
  WidgetTester tester,
  _RecordingAuthRepository repository, {
  required Size size,
  bool dark = false,
  double textScale = 1,
  double keyboardHeight = 0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
  addTearDown(tester.view.reset);
  final auth = AuthBloc(repository);
  addTearDown(auth.close);

  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(path: '/chat', builder: (_, __) => const Text('Chat')),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    BlocProvider.value(
      value: auth,
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
