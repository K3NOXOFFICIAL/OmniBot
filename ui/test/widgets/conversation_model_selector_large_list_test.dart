import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/services/models_dev_catalog_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/widgets/conversation_model_selector.dart';

class _CountingList extends ListBase<ProviderModelOption> {
  _CountingList(this._items);

  final List<ProviderModelOption> _items;
  int reads = 0;

  @override
  int get length => _items.length;
  @override
  set length(int value) => throw UnsupportedError('fixed length');
  @override
  ProviderModelOption operator [](int index) {
    reads++;
    return _items[index];
  }

  @override
  void operator []=(int index, ProviderModelOption value) =>
      throw UnsupportedError('read only');
}

void main() {
  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  Map<String, dynamic> profileMap(String id) => <String, dynamic>{
    'id': id,
    'name': 'Provider $id',
    'baseUrl': 'https://$id.example/v1',
    'configured': true,
    'ready': true,
  };
  final profiles = [
    for (final id in ['p1', 'p2'])
      ModelProviderProfileSummary.fromMap(profileMap(id)),
  ];
  final models = {
    for (final id in ['p1', 'p2', 'p3'])
      id: [
        for (var i = 0; i < 2000; i++)
          ProviderModelOption(id: '$id-$i', displayName: '$id-$i'),
      ],
  };
  final modelRows = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('row-');
  }, skipOffstage: false);

  Future<void> pumpSelector(
    WidgetTester tester, {
    String profileId = 'p2',
    String modelId = 'p2-0',
    bool live = false,
    bool settle = true,
    List<ProviderModelOption>? options,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationModelSelectorContent(
            width: 320,
            maxHeight: 480,
            profiles: live ? const [] : profiles,
            providerModelsByProfileId: live ? const {} : models,
            loadLiveProviders: live,
            options: options,
            modelRowKeyPrefix: 'row',
            currentSelection: ConversationModelSelection(
              providerProfileId: profileId,
              modelId: modelId,
            ),
          ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  testWidgets('builds only visible rows, also while searching', (tester) async {
    await pumpSelector(tester);
    expect(find.text('p2-0'), findsOneWidget);
    expect(modelRows.evaluate().length, lessThan(40));

    await tester.enterText(find.byType(TextField), 'p1-1');
    await tester.pumpAndSettle();
    expect(find.text('p1-1'), findsWidgets);
    expect(find.text('p2-0'), findsNothing);
    expect(modelRows.evaluate().length, lessThan(40));
  });

  testWidgets('opens at a selected model deep in the list', (tester) async {
    await pumpSelector(tester, modelId: 'p2-1500');
    expect(find.text('p2-1500').hitTestable(), findsOneWidget);
    expect(modelRows.evaluate().length, lessThan(40));
  });

  testWidgets('session options build only visible rows', (tester) async {
    await pumpSelector(tester, options: models['p1']);
    expect(find.text('p1-0'), findsOneWidget);
    expect(modelRows.evaluate().length, lessThan(40));
  });

  testWidgets('a deleted current provider falls back to the first one', (
    tester,
  ) async {
    await pumpSelector(tester, profileId: 'deleted');
    expect(find.text('p1-0'), findsOneWidget);
    expect(find.byIcon(Icons.expand_less_rounded), findsOneWidget);
  });

  for (final session in [false, true]) {
    testWidgets(
      'search over a large list is debounced, session options: $session',
      (tester) async {
        await pumpSelector(tester, options: session ? models['p2'] : null);
        await tester.enterText(find.byType(TextField), 'p2-19');
        await tester.pump();
        expect(find.text('p2-0'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'p2-1999');
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('p2-0'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 60));
        expect(modelRows, findsOneWidget);

        // Closing the selector drops a pending search.
        await tester.enterText(find.byType(TextField), '');
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('search over a small list is immediate', (tester) async {
    await pumpSelector(tester, options: models['p1']!.take(199).toList());
    await tester.enterText(find.byType(TextField), 'p1-198');
    await tester.pump();
    expect(modelRows, findsOneWidget);
  });

  testWidgets('session options are filtered once per query', (tester) async {
    final options = _CountingList(models['p1']!);
    await pumpSelector(tester, options: options);
    await tester.enterText(find.byType(TextField), 'p1-1999');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(modelRows, findsOneWidget);

    options.reads = 0;
    tester
        .element(find.byType(ConversationModelSelectorContent))
        .markNeedsBuild();
    await tester.pump();
    expect(modelRows, findsOneWidget);
    expect(options.reads, 0);
  });

  group('live providers', () {
    late int modelCount;
    late List<String> profileIds;
    // Per-provider overrides of an immediate [modelCount] reply.
    final replies = <String, Completer<int>>{};
    setUp(() async {
      profileIds = ['p1', 'p2'];
      replies.clear();
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
      ModelsDevCatalogService.setCatalogForTesting(
        ModelsDevCatalogService.parseCatalog('{}'),
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'listModelProviderProfiles':
                return {
                  'profiles': profileIds.map(profileMap).toList(),
                  'editingProfileId': 'p1',
                };
              case 'fetchProviderModels':
                final id = (call.arguments as Map)['profileId'] as String;
                final count = await replies[id]?.future ?? modelCount;
                return [
                  for (final model in models[id]!.take(count)) model.toMap(),
                ];
            }
            return null;
          });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      ModelsDevCatalogService.resetForTesting();
    });

    testWidgets('many models expand only the current provider', (tester) async {
      modelCount = 2000;
      await pumpSelector(tester, live: true);
      expect(find.byIcon(Icons.expand_less_rounded), findsOneWidget);
      expect(modelRows.evaluate().length, lessThan(40));

      // Collapse the current provider, then open the other one.
      await tester.tap(find.text('Provider p2'));
      await tester.pumpAndSettle();
      expect(modelRows, findsNothing);
      await tester.tap(find.text('Provider p1'));
      await tester.pumpAndSettle();
      expect(find.text('p1-0'), findsOneWidget);
      expect(modelRows.evaluate().length, lessThan(40));
    });

    testWidgets('few models keep every provider expanded', (tester) async {
      modelCount = 2;
      await pumpSelector(tester, live: true);
      expect(find.text('p1-0'), findsOneWidget);
      expect(find.text('p2-0'), findsOneWidget);
    });

    // A loading provider animates forever, so these cannot settle.
    Future<void> pumpLoads(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
    }

    testWidgets('a provider stays closed until the others have loaded', (
      tester,
    ) async {
      modelCount = 2;
      profileIds = ['p1', 'p2', 'p3'];
      final p3 = replies['p3'] = Completer<int>();
      await pumpSelector(tester, live: true, settle: false);
      await pumpLoads(tester);
      expect(find.text('p2-0'), findsOneWidget);
      expect(find.text('p1-0'), findsNothing);

      p3.complete(2000);
      await tester.pumpAndSettle();
      expect(find.text('p2-0'), findsOneWidget);
      expect(find.byIcon(Icons.expand_less_rounded), findsOneWidget);
    });

    testWidgets('a provider opened by hand stays open', (tester) async {
      modelCount = 2;
      profileIds = ['p1', 'p2', 'p3'];
      final p3 = replies['p3'] = Completer<int>();
      await pumpSelector(tester, live: true, settle: false);
      await pumpLoads(tester);
      await tester.tap(find.text('Provider p1'));
      await tester.pump();
      expect(find.text('p1-0'), findsOneWidget);

      p3.complete(2000);
      await tester.pumpAndSettle();
      expect(find.text('p1-0'), findsOneWidget);
    });

    testWidgets('a slow current provider does not collapse open ones', (
      tester,
    ) async {
      modelCount = 2;
      final p2 = replies['p2'] = Completer<int>();
      await pumpSelector(tester, live: true, settle: false);
      await pumpLoads(tester);
      expect(find.text('p1-0'), findsOneWidget);

      p2.complete(150);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.expand_less_rounded), findsNWidgets(1));
      await tester.drag(find.text('p2-3'), const Offset(0, -8000));
      await tester.pumpAndSettle();
      expect(find.text('p1-0'), findsOneWidget);
    });

    testWidgets('retrying a failed provider keeps the others open', (
      tester,
    ) async {
      modelCount = 2;
      profileIds = ['p1', 'p2', 'p3'];
      final p3 = replies['p3'] = Completer<int>();
      await pumpSelector(tester, live: true, settle: false);
      p3.completeError(PlatformException(code: 'offline'));
      await tester.pumpAndSettle();
      expect(find.text('p1-0'), findsOneWidget);

      replies.clear();
      modelCount = 2000;
      final retry = find.byIcon(Icons.refresh_rounded);
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.text('p3-0', skipOffstage: false), findsOneWidget);
      expect(find.text('p1-0'), findsOneWidget);
    });

    testWidgets('a deleted current provider falls back to the first one', (
      tester,
    ) async {
      modelCount = 2000;
      await pumpSelector(tester, live: true, profileId: 'deleted');
      expect(find.text('p1-0'), findsOneWidget);
      expect(find.byIcon(Icons.expand_less_rounded), findsOneWidget);
    });
  });
}
