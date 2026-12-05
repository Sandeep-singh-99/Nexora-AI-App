import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexora_ai_app/app/theme/app_theme.dart';
import 'package:nexora_ai_app/core/network/sse_stream_reader.dart';
import 'package:nexora_ai_app/domain/repositories/settings_repository.dart';
import 'package:nexora_ai_app/presentation/blocs/auth/auth_bloc.dart';
import 'package:nexora_ai_app/presentation/blocs/chat/chat_bloc.dart';
import 'package:nexora_ai_app/presentation/blocs/chat/chat_state.dart';
import 'package:nexora_ai_app/presentation/blocs/conversation/conversation_bloc.dart';
import 'package:nexora_ai_app/presentation/blocs/settings/settings_bloc.dart';
import 'package:nexora_ai_app/presentation/screens/chat/components/message_bubble.dart';
import 'package:nexora_ai_app/presentation/screens/chat/main_chat_screen.dart';

import 'chat_persistence_test.dart'
    show MockChatRepository, MockConversationRepository;
import 'router_redirect_test.dart' show FakeAuthRepository;

class _Settings extends Fake implements SettingsRepository {
  @override
  String getBaseUrl() => 'https://example.com';

  @override
  String getActiveModel() => 'Test model';
}

void main() {
  testWidgets('chat history delete requires confirmation from menu or swipe',
      (tester) async {
    await _openChat(tester, const Size(375, 667), dark: true);
    await tester.tap(find.byTooltip('Open sidebar'));
    await tester.pumpAndSettle();

    final options = find.byTooltip('Options for Project plan');
    final dialog = find.byType(AlertDialog);
    final sidebarTitle = find.widgetWithText(ListTile, 'Project plan');

    await tester.tap(options);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: dialog, matching: find.textContaining('Project plan')),
        findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(sidebarTitle, findsOneWidget);

    await tester.drag(sidebarTitle, const Offset(-220, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete chat?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(sidebarTitle, findsOneWidget);

    await tester.tap(options);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(sidebarTitle, findsNothing);
    expect(find.widgetWithText(ListTile, 'Weekly notes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new and previous chats wait for a tap to open the keyboard',
      (tester) async {
    await _openChat(tester, const Size(375, 667));
    final composer = find.widgetWithText(TextField, 'Message Nexora…');
    final focus = tester.widget<TextField>(composer).focusNode!;
    expect(focus.hasFocus, isFalse);

    await tester.tap(find.text('Research a topic'));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(composer);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(composer);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.byTooltip('Open sidebar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Project plan'));
    await tester.pumpAndSettle();
    expect(find.text('A saved message', findRichText: true), findsOneWidget);
    expect(focus.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(composer);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.dragFrom(const Offset(1, 200), const Offset(285, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'New chat'));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('wide sidebar filters chats and supports archive and reopen', (
    tester,
  ) async {
    await _openChat(tester, const Size(1200, 780));

    expect(find.text('Nexora AI'), findsOneWidget);
    final search = find.widgetWithText(TextField, 'Search chats');
    final searchField = tester.widget<TextField>(search);
    expect(searchField.decoration!.fillColor, AppColors.light.card);
    expect(searchField.style!.color, AppColors.light.textPrimary);
    await tester.enterText(search, 'project');
    await tester.pumpAndSettle();
    expect(find.text('Project plan'), findsOneWidget);
    expect(find.text('Weekly notes'), findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly notes'), findsOneWidget);

    await tester.tap(find.byTooltip('Options for Project plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.text('Archived'), findsOneWidget);

    await tester.tap(find.text('Project plan'));
    await tester.pumpAndSettle();
    expect(find.text('A saved message', findRichText: true), findsOneWidget);
    expect(tester.getSize(find.byType(MessageBubble)).width, 800);

    await tester.tap(find.byTooltip('Close sidebar'));
    await tester.pumpAndSettle();
    expect(search, findsNothing);
    expect(find.text('A saved message', findRichText: true), findsOneWidget);
    await tester.tap(find.byTooltip('Open sidebar'));
    await tester.pumpAndSettle();
    expect(search, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone drawer, composer shortcut, and advanced settings work', (
    tester,
  ) async {
    final chat = await _openChat(
      tester,
      const Size(375, 667),
      dark: true,
      textScale: 1.35,
    );

    expect(find.text('Search chats'), findsNothing);
    await tester.tap(find.byTooltip('Open sidebar'));
    await tester.pumpAndSettle();
    expect(find.text('Search chats'), findsOneWidget);
    await tester.tap(find.text('Documents'));
    await tester.pumpAndSettle();
    expect(find.text('Documents page'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Search chats'), findsNothing);

    await tester.tap(find.byTooltip('Open sidebar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly notes'));
    await tester.pumpAndSettle();
    expect(find.text('Search chats'), findsNothing);
    expect(find.text('Weekly notes'), findsOneWidget);

    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();
    final composer = find.widgetWithText(TextField, 'Message Nexora…');
    await tester.ensureVisible(find.text('Research a topic'));
    await tester.tap(find.text('Research a topic'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(composer).controller!.text,
      startsWith('Research recent AI breakthroughs'),
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    await tester.pumpAndSettle();
    await tester.enterText(composer, 'Draft message');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump();
    expect(tester.widget<TextField>(composer).controller!.text, isEmpty);
    expect(find.byTooltip('Stop generating'), findsOneWidget);
    chat.streamController.add(const SseTokenEvent('Draft reply'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Draft message', findRichText: true), findsOneWidget);

    await tester.tap(find.byTooltip('Stop generating'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Advanced options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Model and API settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a batched reply updates only the active message bubble', (tester) async {
    final chat = await _openChat(tester, const Size(1200, 780));
    await tester.tap(find.text('Project plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Message Nexora…'), 'A prompt');
    await tester.pump();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();
    await tester.pump();
    final bloc = tester.element(find.byType(MainChatScreen)).read<ChatBloc>();
    expect((bloc.state as ChatLoaded).isStreaming, isTrue);
    expect(chat.streamController.hasListener, isTrue);

    final history = find.byWidgetPredicate((widget) =>
        widget is MessageBubble && widget.message.content == 'A saved message');
    final existingBubble = tester.widget<MessageBubble>(history);
    chat.streamController.add(const SseTokenEvent('A streamed reply'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump();
    expect((bloc.state as ChatLoaded).messages.last.content, 'A streamed reply');
    expect(find.text('A streamed reply', findRichText: true), findsOneWidget);
    expect(tester.widget<MessageBubble>(history), same(existingBubble));
  });
}

Future<MockChatRepository> _openChat(
  WidgetTester tester,
  Size size, {
  bool dark = false,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final history = MockConversationRepository();
  final project = await history.createConversation(
    title: 'Project plan',
    model: 'Test model',
  );
  await history.createConversation(title: 'Weekly notes', model: 'Test model');
  await history.addMessage(
    conversationId: project.id,
    content: 'A saved message',
    role: 'assistant',
  );
  final repo = MockChatRepository();
  final chat = ChatBloc(chatRepository: repo, conversationRepository: history);
  final conversations = ConversationBloc(history);
  final auth = AuthBloc(FakeAuthRepository());
  final settings = SettingsBloc(_Settings());
  final router = GoRouter(
    initialLocation: '/chat',
    routes: [
      GoRoute(path: '/chat', builder: (_, __) => const MainChatScreen()),
      GoRoute(
          path: '/settings',
          builder: (_, __) => const Scaffold(body: Text('Settings page'))),
      GoRoute(
        path: '/documents',
        builder: (_, __) => Scaffold(
          appBar: AppBar(),
          body: const Text('Documents page'),
        ),
      ),
    ],
  );
  addTearDown(() async {
    router.dispose();
    await settings.close();
    await auth.close();
    await conversations.close();
    await chat.close();
    await repo.streamController.close();
  });

  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: chat),
        BlocProvider.value(value: conversations),
        BlocProvider.value(value: auth),
        BlocProvider.value(value: settings),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        routerConfig: router,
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
  return repo;
}
