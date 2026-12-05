import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexora_ai_app/app/theme/app_theme.dart';
import 'package:nexora_ai_app/domain/entities/analytics_entity.dart';
import 'package:nexora_ai_app/domain/entities/user_entity.dart';
import 'package:nexora_ai_app/domain/repositories/settings_repository.dart';
import 'package:nexora_ai_app/presentation/blocs/auth/auth_bloc.dart';
import 'package:nexora_ai_app/presentation/blocs/auth/auth_event.dart';
import 'package:nexora_ai_app/presentation/blocs/settings/settings_bloc.dart';
import 'package:nexora_ai_app/presentation/screens/settings/settings_screen.dart';

import 'router_redirect_test.dart' show FakeAuthRepository;

class _SettingsRepository extends Fake implements SettingsRepository {
  @override
  String getBaseUrl() => 'https://example.com';

  @override
  String getActiveModel() => 'Test model';

  @override
  Future<AnalyticsEntity> getAnalytics({String timeframe = 'week'}) async =>
      const AnalyticsEntity(
        totalRequests: 2,
        totalTokensUsed: 321,
        promptTokens: 200,
        completionTokens: 121,
        dailyUsage: [],
        providerBreakdown: [],
      );
}

void main() {
  testWidgets('settings hub fits on a narrow phone and opens memory',
      (tester) async {
    tester.view.devicePixelRatio = 2.8;
    tester.view.physicalSize = const Size(1044, 1344);
    addTearDown(tester.view.reset);

    final auth = AuthBloc(
      FakeAuthRepository()
        ..authenticated = true
        ..currentUser = const UserEntity(
          id: '1',
          email: 'sam@example.com',
          username: 'Sam',
        ),
    )..add(AuthCheckRequested());
    final settings = SettingsBloc(_SettingsRepository());
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        GoRoute(
          path: '/memory',
          builder: (_, __) => const Scaffold(body: Text('Memory screen')),
        ),
      ],
    );
    addTearDown(() async {
      router.dispose();
      await settings.close();
      await auth.close();
    });

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: auth),
          BlocProvider.value(value: settings),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.darkTheme,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final title = find.text('Memory & Knowledge Graph');
    final badge = find.text('Graph Engine');
    expect(
        tester.getTopLeft(badge).dy, greaterThan(tester.getTopLeft(title).dy));
    expect(tester.takeException(), isNull);

    final scrollView = find.byType(Scrollable).first;
    final tokens = find.text('321 tokens');
    await tester.scrollUntilVisible(tokens, 300, scrollable: scrollView);
    expect(tokens, findsOneWidget);
    tester.state<ScrollableState>(scrollView).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.text('Memory screen'), findsOneWidget);
  });
}
