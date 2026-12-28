import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/model_provider_setting/model_provider_detail_page.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_model_list.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_models_tab.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_setting_models.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/services/models_dev_catalog_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';

/// Counts how often one of its elements is read.
class _CountingList extends ListBase<ProviderModelItem> {
  _CountingList(this._items);

  final List<ProviderModelItem> _items;
  int reads = 0;

  @override
  int get length => _items.length;

  @override
  set length(int value) => throw UnsupportedError('fixed');

  @override
  ProviderModelItem operator [](int index) {
    reads++;
    return _items[index];
  }

  @override
  void operator []=(int index, ProviderModelItem value) =>
      throw UnsupportedError('fixed');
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
  const prefixes = [
    'gpt', 'claude', 'gemini', 'deepseek', 'qwen', 'glm', //
    'kimi', 'minimax', 'grok', 'llama', 'mistral', 'unknown',
  ];
  List<ProviderModelOption> catalog(int count) => [
    for (var i = 0; i < count; i++)
      ProviderModelOption(
        id: '${prefixes[i % 12]}-m$i',
        displayName: '${prefixes[i % 12]}-m$i',
      ),
  ];
  final tenThousand = catalog(10000);
  late List<ProviderModelOption> models;

  setUp(() async {
    models = tenThousand;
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

  final toggleAll = find.byKey(
    const ValueKey('provider-model-group-toggle-button'),
  );
  final openAiHeader = find.byKey(const Key('provider-model-group-openai'));
  Finder tiles({required bool headers}) => find.byWidgetPredicate(
    (w) =>
        w is ProviderModelListEntryTile && (w.entry.item == null) == headers,
    skipOffstage: false,
  );
  final rows = tiles(headers: false);
  final headers = tiles(headers: true);

  Future<void> pumpHome(WidgetTester tester, Widget home) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.lightTheme,
        home: home,
      ),
    );
  }

  Future<void> pumpPage(WidgetTester tester) async {
    await pumpHome(
      tester,
      ModelProviderDetailPage(
        initialProfile: profile,
        initialTab: ProviderDetailTab.models,
        initialRemoteModels: models,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('provider-model-search-field')),
        matching: find.byType(TextField),
      ),
      query,
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
  }

  Future<List<String>> storedHidden() =>
      ModelProviderConfigService.getHiddenChatModelIds(profileId: profile.id);

  testWidgets('10,000 models start collapsed, expand and collapse', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(rows, findsNothing);
    expect(headers, findsNWidgets(12));

    await tester.tap(toggleAll);
    await tester.pumpAndSettle();
    expect(rows, findsWidgets);
    expect(rows.evaluate().length, lessThan(60));

    await tester.tap(toggleAll);
    await tester.pumpAndSettle();
    expect(rows, findsNothing);

    // One tap opens a group that starts collapsed.
    await tester.tap(openAiHeader);
    await tester.pumpAndSettle();
    expect(rows, findsWidgets);
    expect(rows.evaluate().length, lessThan(60));
  });

  testWidgets('groups start open up to 200 models and collapsed above', (
    tester,
  ) async {
    models = catalog(200);
    await pumpPage(tester);
    expect(rows, findsWidgets);

    models = catalog(201);
    await tester.tap(find.byKey(const Key('provider-fetch-models-button')));
    await tester.pumpAndSettle();
    expect(rows, findsNothing);
  });

  testWidgets('search opens groups with hits, also after collapse all', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(toggleAll);
    await tester.pumpAndSettle();
    await tester.tap(toggleAll);
    await tester.pumpAndSettle();
    expect(rows, findsNothing);

    // Hits gpt-m1200, claude-m1201 and so on: more than one group.
    await search(tester, '-m120');
    expect(headers.evaluate().length, greaterThan(1));
    expect(rows, findsWidgets);

    // A group closed during the search stays closed.
    final open = rows.evaluate().length;
    await tester.tap(openAiHeader);
    await tester.pumpAndSettle();
    expect(rows.evaluate().length, lessThan(open));

    await search(tester, '');
    expect(rows, findsNothing);
  });

  testWidgets('search matches the group name', (tester) async {
    await pumpPage(tester);
    // No model has this text in its own fields.
    await search(tester, 'openai');
    expect(find.text('Matching 834 of 10000 models'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('provider-model-gpt-m0')),
      findsOneWidget,
    );
  });

  for (final viaMenu in [true, false]) {
    final action = viaMenu ? 'Enable All' : 'batch Enable';

    Future<void> enable(WidgetTester tester) async {
      if (viaMenu) {
        await tester.tap(find.byKey(const Key('provider-models-more-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Enable All'));
      } else {
        await tester.tap(
          find.byKey(const Key('provider-batch-show-chat-button')),
        );
      }
      await tester.pumpAndSettle();
    }

    Future<void> pumpWithHidden(WidgetTester tester, int hidden) async {
      await ModelProviderConfigService.saveHiddenChatModelIds(
        profileId: profile.id,
        ids: [for (final model in models.take(hidden)) model.id],
      );
      await pumpPage(tester);
      if (viaMenu) return;
      await tester.tap(openAiHeader);
      await tester.pumpAndSettle();
      await tester.longPress(
        find.byKey(const ValueKey('provider-model-gpt-m0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
    }

    testWidgets('$action asks before it enables 101 models', (tester) async {
      await pumpWithHidden(tester, 101);
      await enable(tester);
      final title = find.text('Enable 101 models?');
      expect(title, findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      expect(await storedHidden(), hasLength(101));

      await enable(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Enable'));
      await tester.pumpAndSettle();
      expect(await storedHidden(), isEmpty);
    });

    testWidgets('$action enables 100 models without asking', (tester) async {
      await pumpWithHidden(tester, 100);
      await enable(tester);
      expect(find.text('Enable 100 models?'), findsNothing);
      expect(await storedHidden(), isEmpty);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    });
  }

  testWidgets('a rebuild without a change does not read the models again', (
    tester,
  ) async {
    final items = _CountingList([
      for (final model in tenThousand)
        ProviderModelItem(model: model, source: ProviderModelSource.manual),
    ]);
    final groups = [MapEntry('openai', items.toList())];
    final hidden = <String>{};
    final scrollController = ScrollController();
    final searchController = TextEditingController();
    final elapsed = ValueNotifier<int>(0);
    addTearDown(scrollController.dispose);
    addTearDown(searchController.dispose);
    addTearDown(elapsed.dispose);
    Future<void> pumpTab() => pumpHome(
      tester,
      Scaffold(
        body: ProviderModelsTab(
          scrollController: scrollController,
          profile: profile,
          readOnly: false,
          isFetchingModels: false,
          fetchElapsedSeconds: elapsed,
          isFetchOutdated: false,
          canFetchModels: true,
          missingConfigItem: null,
          fetchErrorDiagnosis: null,
          searchController: searchController,
          searchQuery: '',
          allModelItems: items,
          filteredModelItems: items,
          filteredModelGroups: groups,
          hiddenChatModelIds: hidden,
          expandedModelGroups: const {},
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
    );

    await pumpTab();
    await tester.pumpAndSettle();
    expect(items.reads, greaterThan(0));
    items.reads = 0;
    await pumpTab();
    expect(items.reads, 0);

    await tester.longPress(find.byKey(const ValueKey('provider-model-gpt-m0')));
    await tester.pumpAndSettle();
    expect(find.text('1 models selected'), findsOneWidget);
    expect(find.text('Delete Manual (1)'), findsOneWidget);
    items.reads = 0;
    await pumpTab();
    expect(items.reads, 0);
  });
}
