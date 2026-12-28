import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/model_provider_setting/model_provider_detail_page.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_model_list.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_models_tab.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_setting_models.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/services/models_dev_catalog_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/widgets/omni_glass.dart';

/// Records its id each time a row is created for it.
class _RecordingModel extends ProviderModelOption {
  _RecordingModel(String id, this.rowsCreated) : super(id: id, displayName: id);

  final List<String> rowsCreated;

  @override
  String get displayName {
    rowsCreated.add(id);
    return super.displayName;
  }
}

void main() {
  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  const profile = ModelProviderProfileSummary(
    id: 'provider-1',
    name: 'Provider 1',
    baseUrl: 'https://example.com/v1',
    apiKey: 'sk-demo',
    customHeaders: <String, String>{},
    sourceType: 'custom',
    readOnly: false,
    ready: true,
    statusText: '',
    configured: true,
  );
  final openAiModels = [
    for (var i = 0; i < 2000; i++)
      ProviderModelOption(id: 'gpt-$i', displayName: 'gpt-$i'),
  ];
  final mixedModels = [
    for (var i = 0; i < 1000; i++) ...[
      ProviderModelOption(id: 'gpt-$i', displayName: 'gpt-$i'),
      ProviderModelOption(id: 'claude-$i', displayName: 'claude-$i'),
    ],
  ];
  late List<ProviderModelOption> models;

  setUp(() async {
    models = openAiModels;
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    ModelsDevCatalogService.setCatalogForTesting(
      ModelsDevCatalogService.parseCatalog('{}'),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'fetchProviderModels') return null;
          return models.map((model) => model.toMap()).toList();
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    ModelsDevCatalogService.resetForTesting();
  });

  Finder row(String id) => find.byKey(ValueKey<String>('provider-model-$id'));
  final modelRows = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return widget is InkWell &&
        key is ValueKey<String> &&
        RegExp(r'^provider-model-(gpt|claude)-\d+$').hasMatch(key.value);
  }, skipOffstage: false);

  Future<void> pumpPage(
    WidgetTester tester, {
    ProviderDetailTab tab = ProviderDetailTab.models,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ModelProviderDetailPage(
          initialProfile: profile,
          initialTab: tab,
          initialRemoteModels: models,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('one large group builds only the rows near the viewport', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(row('gpt-0'), findsOneWidget);
    expect(modelRows.evaluate().length, lessThan(60));

    await tester.drag(row('gpt-3'), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(row('gpt-0'), findsNothing);
    expect(modelRows, findsWidgets);
    expect(modelRows.evaluate().length, lessThan(60));
  });

  testWidgets('models tab is built on first open and then kept', (
    tester,
  ) async {
    await pumpPage(tester, tab: ProviderDetailTab.connection);
    expect(modelRows, findsNothing);

    await tester.tap(find.byKey(const ValueKey('provider-detail-tab-models')));
    await tester.pumpAndSettle();
    expect(row('gpt-0'), findsOneWidget);

    await tester.longPress(row('gpt-0'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('provider-detail-tab-connection')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('provider-detail-tab-models')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('provider-model-batch-bar')),
      findsOneWidget,
    );
  });

  testWidgets('chips keep their place when the list offset is stored', (
    tester,
  ) async {
    models = [
      for (var i = 0; i < 300; i++)
        ProviderModelOption(
          id: 'gpt-$i',
          displayName: 'gpt-$i',
          inputModalities: [for (var m = 0; m < 12; m++) 'modality$m'],
        ),
    ];
    await pumpPage(tester);
    await tester.drag(row('gpt-3'), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.drag(row('gpt-9'), const Offset(0, -2000));
    await tester.pumpAndSettle();

    final strips = find.descendant(
      of: find.byType(ProviderModelsTab),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      ),
    );
    expect(strips, findsWidgets);
    for (final strip in tester.stateList<ScrollableState>(strips)) {
      expect(strip.position.pixels, 0);
    }
  });

  testWidgets('search over a large list is debounced', (tester) async {
    await pumpPage(tester);
    final field = find.descendant(
      of: find.byKey(const Key('provider-model-search-field')),
      matching: find.byType(TextField),
    );

    await tester.enterText(field, 'gpt-19');
    await tester.pump();
    expect(row('gpt-0'), findsOneWidget);
    await tester.enterText(field, 'gpt-1999');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(row('gpt-1999'), findsOneWidget);
    expect(modelRows, findsOneWidget);

    await tester.enterText(field, '');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(row('gpt-0'), findsOneWidget);
    expect(modelRows.evaluate().length, lessThan(60));
  });

  testWidgets('select all covers rows that are not built', (tester) async {
    await pumpPage(tester);
    await tester.longPress(row('gpt-0'));
    await tester.pumpAndSettle();
    expect(find.text('1 models selected'), findsOneWidget);
    expect(modelRows.evaluate().length, lessThan(60));

    await tester.tap(find.text('Select All'));
    await tester.pumpAndSettle();
    expect(find.text('2000 models selected'), findsOneWidget);

    await tester.tap(find.byKey(const Key('provider-batch-hide-chat-button')));
    await tester.pumpAndSettle();
    expect(
      await ModelProviderConfigService.getHiddenChatModelIds(
        profileId: profile.id,
      ),
      hasLength(2000),
    );
  });

  testWidgets('hiding one model from chat updates its lazy row', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(
      find.byKey(const Key('provider-chat-model-visibility-toggle-gpt-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('2000 models · 1999 enabled'), findsOneWidget);
    expect(
      await ModelProviderConfigService.getHiddenChatModelIds(
        profileId: profile.id,
      ),
      ['gpt-1'],
    );
    expect(modelRows.evaluate().length, lessThan(60));
  });

  testWidgets('collapsed groups have no rows and expand again', (tester) async {
    models = mixedModels;
    await pumpPage(tester);
    expect(modelRows, findsNothing);

    final toggleAll = find.byKey(
      const ValueKey('provider-model-group-toggle-button'),
    );
    await tester.tap(toggleAll);
    await tester.pumpAndSettle();
    expect(modelRows, findsWidgets);
    expect(modelRows.evaluate().length, lessThan(60));

    await tester.tap(toggleAll);
    await tester.pump();
    expect(modelRows, findsNothing);
    await tester.pumpAndSettle();

    final openAiHeader = find.byKey(const Key('provider-model-group-openai'));
    expect(openAiHeader, findsOneWidget);
    expect(
      find.byKey(const Key('provider-model-group-anthropic')),
      findsOneWidget,
    );
    await tester.tap(openAiHeader);
    await tester.pumpAndSettle();
    expect(row('gpt-0'), findsOneWidget);
    expect(row('claude-0'), findsNothing);
    expect(modelRows.evaluate().length, lessThan(60));

    await tester.drag(row('gpt-3'), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(modelRows, findsWidgets);
    expect(modelRows.evaluate().length, lessThan(60));
  });

  testWidgets('manual model changes update an active search', (tester) async {
    await pumpPage(tester);
    final field = find.descendant(
      of: find.byKey(const Key('provider-model-search-field')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'gpt-1999');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(modelRows, findsOneWidget);

    Finder dialog(Type type) => find.descendant(
      of: find.byType(OmniGlassAlertDialog),
      matching: find.byType(type),
    );
    await tester.tap(find.byKey(const Key('provider-add-manual-model-button')));
    await tester.pumpAndSettle();
    await tester.enterText(dialog(TextField), 'gpt-19990');
    await tester.tap(dialog(TextButton).last);
    await tester.pumpAndSettle();
    expect(row('gpt-19990'), findsOneWidget);
    expect(row('gpt-1999'), findsOneWidget);

    await tester.longPress(row('gpt-19990'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('provider-batch-delete-manual-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(dialog(TextButton).last);
    await tester.pumpAndSettle();
    expect(row('gpt-19990'), findsNothing);
    expect(row('gpt-1999'), findsOneWidget);
  });

  testWidgets('rows are created once, and only for groups near the viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    final rowsCreated = <String>[];
    final groups = [
      for (final (group, prefix) in [
        ('openai', 'gpt'),
        ('anthropic', 'claude'),
      ])
        MapEntry(group, [
          for (var i = 0; i < 100; i++)
            ProviderModelItem(
              model: _RecordingModel('$prefix-$i', rowsCreated),
              source: ProviderModelSource.remote,
            ),
        ]),
    ];
    final items = [for (final group in groups) ...group.value];
    final scrollController = ScrollController();
    final searchController = TextEditingController();
    addTearDown(scrollController.dispose);
    addTearDown(searchController.dispose);
    Future<void> pumpTab({required bool expanded}) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ProviderModelsTab(
            scrollController: scrollController,
            profile: profile,
            readOnly: false,
            isFetchingModels: false,
            fetchElapsedSeconds: ValueNotifier<int>(0),
            isFetchOutdated: false,
            canFetchModels: true,
            missingConfigItem: null,
            fetchErrorDiagnosis: null,
            searchController: searchController,
            searchQuery: '',
            allModelItems: items,
            filteredModelItems: items,
            filteredModelGroups: groups,
            hiddenChatModelIds: const {},
            expandedModelGroups: {'provider-1::openai': expanded},
            modelTestStates: const {},
            onFetchModels: () {},
            onAddManualModel: () {},
            onSwitchToConnectionTab: () {},
            onSetModelVisibleInChat: (_, _) async => true,
            onBatchSetVisibleInChat: (_, _) async {},
            onDeleteManualModels: (_) async {},
            onToggleModelGroup: (_) {},
            onToggleAllModelGroups: () {},
            onTestModel: (_) async => const ModelTestState(),
          ),
        ),
      ),
    );

    await pumpTab(expanded: true);
    await tester.pumpAndSettle();
    expect(rowsCreated, contains('gpt-0'));
    expect(rowsCreated.where((id) => id.startsWith('claude')), isEmpty);

    await pumpTab(expanded: false);
    rowsCreated.clear();
    await tester.pump(const Duration(milliseconds: 40));
    expect(row('gpt-0'), findsNothing);
    expect(rowsCreated.where((id) => id.startsWith('gpt')), isEmpty);
  });

  group('147 models in 12 groups', () {
    const prefixes = [
      'gpt', 'claude', 'gemini', 'deepseek', 'qwen', 'glm', //
      'kimi', 'minimax', 'grok', 'llama', 'mistral', 'unknown',
    ];
    List<ProviderModelOption> catalog({
      List<String> inputModalities = const [],
    }) => [
      for (var i = 0; i < 147; i++)
        ProviderModelOption(
          id: '${prefixes[i % 12]}-m$i',
          displayName: '${prefixes[i % 12]}-m$i',
          inputModalities: inputModalities,
        ),
    ];

    final list = find.byKey(
      const PageStorageKey<String>('provider-models-tab-scroll'),
    );

    /// Scrolls from top to bottom. Every screen must be filled by rows that
    /// touch each other. Returns the row keys in order.
    Future<List<String>> walkList(WidgetTester tester) async {
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position;
      final viewport = tester.getRect(list);
      final seen = <String>[];
      position.jumpTo(0);
      await tester.pump();
      while (true) {
        final tiles = [
          for (final element
              in find.byType(ProviderModelListEntryTile).evaluate())
            (
              (element.widget as ProviderModelListEntryTile).entry.key,
              tester.getRect(find.byElementPredicate((e) => e == element)),
            ),
        ]..sort((a, b) => a.$2.top.compareTo(b.$2.top));
        for (var i = 1; i < tiles.length; i++) {
          expect(
            tiles[i].$2.top,
            moreOrLessEquals(tiles[i - 1].$2.bottom, epsilon: 0.01),
            reason: 'gap before ${tiles[i].$1}',
          );
        }
        for (final (key, _) in tiles) {
          if (!seen.contains(key)) seen.add(key);
        }
        if (position.pixels >= position.maxScrollExtent) {
          expect(tiles.last.$2.bottom, lessThanOrEqualTo(viewport.bottom));
          return seen;
        }
        expect(tiles.last.$2.bottom, greaterThanOrEqualTo(viewport.bottom));
        position.jumpTo(
          (position.pixels + 400).clamp(0, position.maxScrollExtent),
        );
        await tester.pump();
      }
    }

    testWidgets('has no gap after fetch, refresh, toggle, tab and search', (
      tester,
    ) async {
      models = const [];
      await pumpPage(tester);
      tester.view.physicalSize = const Size(411, 914);
      await tester.pumpAndSettle();
      final fetch = find.byKey(const Key('provider-fetch-models-button'));

      models = catalog();
      await tester.tap(fetch);
      await tester.pumpAndSettle();
      final all = await walkList(tester);
      expect(all, hasLength(147 + 12));
      expect(all.where((key) => key.contains('group:')), hasLength(12));

      // The rows get a line of chips, as they do after a metadata refresh.
      await tester.drag(list, const Offset(0, 20000));
      await tester.pumpAndSettle();
      models = catalog(inputModalities: ['text', 'image', 'audio']);
      await tester.tap(fetch);
      await tester.pumpAndSettle();
      expect(await walkList(tester), all);

      await tester.drag(list, const Offset(0, 20000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('provider-model-group-openai')));
      await tester.pumpAndSettle();
      final collapsed = [
        for (final key in all)
          if (!key.contains('model:gpt-')) key,
      ];
      expect(collapsed.length, lessThan(all.length));
      expect(await walkList(tester), collapsed);

      await tester.tap(
        find.byKey(const ValueKey('provider-detail-tab-connection')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('provider-detail-tab-models')),
      );
      await tester.pumpAndSettle();
      expect(await walkList(tester), collapsed);

      await tester.drag(list, const Offset(0, 20000));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('provider-model-search-field')),
          matching: find.byType(TextField),
        ),
        'claude',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(await walkList(tester), [
        for (final key in all)
          if (key.contains('model:claude-')) key,
      ]);
    });
  });
}
