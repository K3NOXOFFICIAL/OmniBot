import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/model_provider_setting/model_provider_detail_page.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_setting_models.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/services/models_dev_catalog_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';

void main() {
  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  const outdatedText = 'The connection changed while fetching';
  const helpText = 'Shows what the provider sends for this key.';
  final fetchButton = find.byKey(const Key('provider-fetch-models-button'));
  final outdatedBanner = find.byKey(
    const Key('provider-model-fetch-outdated-banner'),
  );
  Finder row(String id) => find.byKey(ValueKey<String>('provider-model-$id'));

  /// One entry per fetch, answered by the test.
  late List<Completer<Object?>> fetches;

  setUp(() async {
    fetches = [];
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    ModelsDevCatalogService.setCatalogForTesting(
      ModelsDevCatalogService.parseCatalog('{}'),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'fetchProviderModels':
              fetches.add(Completer<Object?>());
              return fetches.last.future;
            case 'saveModelProviderProfile':
              final args = Map<dynamic, dynamic>.from(call.arguments as Map);
              return {
                ...args,
                'id': 'provider-1',
                'sourceType': 'custom',
                'ready': true,
                'configured': true,
                'revision': 2,
              };
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    ModelsDevCatalogService.resetForTesting();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    String sourceType = 'custom',
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: GoRouterManager.rootNavigatorKey,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.lightTheme,
        home: ModelProviderDetailPage(
          initialProfile: ModelProviderProfileSummary(
            id: 'provider-1',
            name: 'Provider 1',
            baseUrl: 'https://example.com/v1',
            apiKey: 'sk-demo',
            customHeaders: const <String, String>{},
            sourceType: sourceType,
            readOnly: false,
            ready: true,
            statusText: '',
            configured: true,
          ),
          initialTab: ProviderDetailTab.models,
          initialRemoteModels: const [
            ProviderModelOption(id: 'gpt-old', displayName: 'gpt-old'),
          ],
        ),
      ),
    );
    // Opening the page fetches once by itself.
    await tester.pump(const Duration(milliseconds: 500));
    fetches.single.complete([
      {'id': 'gpt-old', 'displayName': 'gpt-old'},
    ]);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    fetches.clear();
  }

  Future<void> tapFetch(WidgetTester tester) async {
    await tester.tap(fetchButton);
    await tester.pump();
    await tester.pump();
  }

  Future<void> changeApiKey(WidgetTester tester) async {
    await tester.tap(
      find.byKey(const ValueKey('provider-detail-tab-connection')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
      find.byKey(const Key('provider-api-key-field')),
      'sk-new',
    );
    await tester.tap(find.byKey(const ValueKey('provider-detail-tab-models')));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('a fetch counts the seconds and reports how many models came', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapFetch(tester);
    expect(find.text('Fetching models… 0 s'), findsOneWidget);
    expect(
      find.descendant(
        of: fetchButton,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Fetching models… 2 s'), findsOneWidget);

    fetches.single.complete([
      for (var i = 0; i < 3; i++) {'id': 'gpt-$i', 'displayName': 'gpt-$i'},
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Fetched 3 models'), findsOneWidget);
    expect(find.text('Fetch Models'), findsOneWidget);
    expect(row('gpt-2'), findsOneWidget);
    expect(outdatedBanner, findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('a failed fetch keeps the list and shows the reason', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapFetch(tester);
    fetches.single.completeError(
      PlatformException(
        code: 'FETCH_PROVIDER_MODELS_ERROR',
        message: 'HTTP 401 Unauthorized',
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(row('gpt-old'), findsOneWidget);
    expect(
      find.byKey(const Key('provider-model-fetch-error-banner')),
      findsOneWidget,
    );
    expect(outdatedBanner, findsNothing);
  });

  for (final fails in [false, true]) {
    testWidgets(
      'a ${fails ? 'failure' : 'result'} for a changed connection is reported '
      'and can be fetched again',
      (tester) async {
        await pumpPage(tester);
        await tapFetch(tester);
        await changeApiKey(tester);
        expect(outdatedBanner, findsNothing);
        if (fails) {
          fetches.single.completeError(PlatformException(code: 'E'));
        } else {
          fetches.single.complete([
            {'id': 'gpt-stale', 'displayName': 'gpt-stale'},
          ]);
        }
        await tester.pumpAndSettle(const Duration(seconds: 3));
        expect(
          find.descendant(of: outdatedBanner, matching: find.text(outdatedText)),
          findsOneWidget,
        );
        expect(row('gpt-old'), findsOneWidget);
        expect(row('gpt-stale'), findsNothing);
        expect(
          find.byKey(const Key('provider-model-fetch-error-banner')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const Key('provider-model-fetch-again-button')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(fetches, hasLength(2));
        expect(outdatedBanner, findsNothing);
        fetches.last.complete([
          {'id': 'gpt-new', 'displayName': 'gpt-new'},
        ]);
        await tester.pumpAndSettle(const Duration(seconds: 3));
        expect(row('gpt-new'), findsOneWidget);
        expect(outdatedBanner, findsNothing);
      },
    );
  }

  testWidgets('leaving the page during a fetch stops the counter', (
    tester,
  ) async {
    await pumpPage(tester);
    await tapFetch(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    fetches.single.complete(const <Object>[]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the help line is for providers with a key of the user', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.text(helpText), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpPage(tester, sourceType: 'omnibot_official');
    expect(find.text(helpText), findsNothing);
  });
}
