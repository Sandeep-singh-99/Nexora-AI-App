import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora_ai_app/app/theme/app_theme.dart';
import 'package:nexora_ai_app/domain/entities/memory_entity.dart';
import 'package:nexora_ai_app/domain/repositories/memory_repository.dart';
import 'package:nexora_ai_app/presentation/blocs/memory/memory_bloc.dart';
import 'package:nexora_ai_app/presentation/screens/memory/memory_screen.dart';

class _MemoryRepository extends Fake implements MemoryRepository {
  final memories = [
    MemoryEntity(
      id: '1',
      content: 'Use concise weekly summaries.',
      category: 'Work',
      createdAt: DateTime(2026, 11, 19),
    ),
    MemoryEntity(
      id: '2',
      content: 'Prefer Dart examples.',
      category: 'Coding',
      createdAt: DateTime(2026, 11, 20),
    ),
  ];
  int loads = 0;
  int graphLoads = 0;
  bool failLoad = false;

  @override
  Future<List<MemoryEntity>> getMemories(
      {String? category, String? query}) async {
    loads++;
    if (failLoad) throw StateError('Unable to load memories');
    return List.of(memories);
  }

  @override
  Future<KnowledgeGraphEntity> getKnowledgeGraph() async {
    graphLoads++;
    return const KnowledgeGraphEntity(
        nodes: [
          GraphNode(id: '1', label: 'Flutter', type: 'topic'),
          GraphNode(id: '2', label: 'Dart', type: 'tool'),
          GraphNode(id: '3', label: 'Testing', type: 'topic'),
          GraphNode(id: '4', label: 'Design', type: 'topic'),
        ],
        edges: [
          GraphEdge(
              sourceId: '1', targetId: '2', relationship: 'uses_language'),
          GraphEdge(sourceId: '3', targetId: '4', relationship: 'supports'),
        ],
      );
  }

  @override
  Future<MemoryEntity> createMemory({
    required String content,
    required String category,
  }) async {
    final memory = MemoryEntity(
      id: 'new',
      content: content,
      category: category,
      createdAt: DateTime(2026, 11, 21),
    );
    memories.add(memory);
    return memory;
  }

  @override
  Future<void> deleteMemory(String id) async {
    memories.removeWhere((memory) => memory.id == id);
  }
}

void main() {
  testWidgets('wide library combines search and category filtering',
      (tester) async {
    final repo = _MemoryRepository();
    await _openMemory(tester, repo, size: const Size(1200, 850));

    expect(find.text('Use concise weekly summaries.'), findsOneWidget);
    expect(find.text('Prefer Dart examples.'), findsOneWidget);

    final search = find.widgetWithText(TextField, 'Search memories');
    await tester.enterText(search, 'Dart');
    await tester.pumpAndSettle();
    expect(find.text('Prefer Dart examples.'), findsOneWidget);
    expect(find.text('Use concise weekly summaries.'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Work'));
    await tester.pumpAndSettle();
    expect(find.text('No matching memories'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Use concise weekly summaries.'), findsOneWidget);
    expect(repo.loads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark phone validates memory input and confirms deletion',
      (tester) async {
    final repo = _MemoryRepository();
    await _openMemory(
      tester,
      repo,
      size: const Size(375, 667),
      dark: true,
      textScale: 1.6,
    );
    await tester.tap(find.byTooltip('Add memory'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save memory'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a fact or preference'), findsOneWidget);

    await tester.enterText(
        find.byType(TextFormField).first, 'Use British English.');
    await tester.tap(find.text('Save memory'));
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    expect(repo.memories.last.category, 'General');

    final scrollView = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    final delete = find.descendant(
      of: find.byKey(const ValueKey('new')),
      matching: find.byTooltip('Delete memory'),
    );
    await tester.scrollUntilVisible(delete, 120, scrollable: scrollView);
    await Scrollable.ensureVisible(tester.element(delete), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('Delete memory?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.memories.length, 3);

    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete memory'));
    await tester.pumpAndSettle();
    expect(repo.memories.where((memory) => memory.id == 'new'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('graph fills the tab and keeps node selection and zoom controls',
      (tester) async {
    final repo = _MemoryRepository();
    await _openMemory(tester, repo, size: const Size(1024, 850));
    expect(find.text('Prefer Dart examples.'), findsOneWidget);
    expect(repo.graphLoads, 0);
    await tester.tap(find.text('Graph'));
    await tester.pumpAndSettle();
    expect(repo.graphLoads, 1);

    expect(find.text('What Nexora remembers'), findsNothing);
    expect(find.text('Search memories'), findsNothing);
    expect(find.text('Add memory'), findsNothing);
    expect(find.text('Connections'), findsNothing);
    expect(find.text('uses language'), findsNothing);

    final node = find.text('Flutter');
    await tester.tap(node);
    await tester.pumpAndSettle();
    expect(
      find.ancestor(
        of: node,
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.selected == true,
        ),
      ),
      findsOneWidget,
    );

    final canvas = find.byType(InteractiveViewer);
    expect(tester.getSize(canvas).height, greaterThan(600));
    final view = tester.widget<InteractiveViewer>(canvas);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pumpAndSettle();
    expect(view.transformationController!.value.getMaxScaleOnAxis(),
        greaterThan(1));
    await tester.tap(find.byTooltip('Reset graph view'));
    await tester.pumpAndSettle();
    expect(view.transformationController!.value.isIdentity(), isTrue);
    await tester.tap(find.byTooltip('Zoom out'));
    await tester.pumpAndSettle();
    expect(
        view.transformationController!.value.getMaxScaleOnAxis(), lessThan(1));
    await tester.tap(find.byTooltip('Reset graph view'));
    tester.view.physicalSize = const Size(375, 667);
    await tester.pumpAndSettle();
    expect(tester.getSize(canvas).height, greaterThan(440));
    expect(node.hitTestable(), findsOneWidget);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Add memory'), findsOneWidget);
    expect(find.text('What Nexora remembers'), findsOneWidget);
    await tester.tap(find.text('Graph'));
    await tester.pumpAndSettle();
    expect(repo.graphLoads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('load failure offers a retry', (tester) async {
    final repo = _MemoryRepository()..failLoad = true;
    await _openMemory(tester, repo, size: const Size(667, 375));
    final reload = find.text('Reload memory');
    await tester.scrollUntilVisible(reload.hitTestable(), 100);
    repo.failLoad = false;
    await tester.tap(reload);
    await tester.pumpAndSettle();
    expect(repo.loads, 2);
    final search = find.widgetWithText(TextField, 'Search memories');
    await tester.scrollUntilVisible(
      search.hitTestable(),
      -80,
      scrollable: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    expect(search.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openMemory(
  WidgetTester tester,
  _MemoryRepository repo, {
  required Size size,
  bool dark = false,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final memory = MemoryBloc(repo);
  addTearDown(memory.close);
  await tester.pumpWidget(
    BlocProvider.value(
      value: memory,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const MemoryScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
