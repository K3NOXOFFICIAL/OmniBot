import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/model_provider_setting/model_provider_detail_page.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_setting_models.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';

const _channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
const _storedBody = '{"user":"secret-token"}';

const _extraBodyField = Key('provider-extra-body-field');
const _timeoutField = Key('provider-timeout-field');
const _maxRetriesField = Key('provider-max-retries-field');
const _nameField = Key('provider-name-field');

/// Mirrors the native store: absent key keeps, null clears, and the extra body
/// text is only returned to the editor.
class _NativeStore {
  _NativeStore({this.readOnly = false, this.editorReturnsBody = true});

  final bool readOnly;
  final bool editorReturnsBody;
  String name = 'Provider 1';
  String wireApi = 'chat_completions';
  final Map<String, Object?> options = {
    'extraBody': _storedBody,
    'timeoutSeconds': 90,
    'maxRetries': 2,
  };
  final List<Map<dynamic, dynamic>> saves = [];

  Map<String, Object?> _profile({required bool includeBody}) => {
    'id': 'provider-1',
    'name': name,
    'baseUrl': 'https://api.example.com/v1',
    'hasApiKey': true,
    'sourceType': 'custom',
    'readOnly': readOnly,
    'ready': true,
    'configured': true,
    'protocolType': 'openai_compatible',
    'wireApi': wireApi,
    'requestOptions': {
      ...options,
      'extraBody': includeBody ? options['extraBody'] : null,
      'hasExtraBody': options['extraBody'] != null,
    },
  };

  Future<Object?> handle(MethodCall call) async {
    switch (call.method) {
      case 'listModelProviderProfiles':
        return {
          'profiles': [_profile(includeBody: false)],
          'editingProfileId': 'provider-1',
        };
      case 'setEditingModelProviderProfile':
        return _profile(includeBody: editorReturnsBody);
      case 'saveModelProviderProfile':
        final args = call.arguments as Map;
        saves.add(args);
        name = args['name'] as String;
        wireApi = args['wireApi'] as String;
        final next = args['requestOptions'] as Map? ?? const {};
        for (final key in next.keys) {
          options[key as String] = next[key];
        }
        return _profile(includeBody: false);
      case 'fetchProviderModels':
        return [];
    }
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });
  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  Future<void> openEditor(
    WidgetTester tester,
    _NativeStore store, {
    bool expand = true,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    messenger.setMockMethodCallHandler(_channel, store.handle);
    final profile = await ModelProviderConfigService.setEditingProfile(
      'provider-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ModelProviderDetailPage(
          initialProfile: profile,
          isNew: false,
          initialTab: ProviderDetailTab.connection,
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (expand) {
      await tester.tap(
        find.byKey(const Key('provider-advanced-settings-toggle')),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> edit(WidgetTester tester, Key field, String text) async {
    await tester.enterText(find.byKey(field), text);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
  }

  String textOf(WidgetTester tester, Key field) =>
      tester.widget<TextField>(find.byKey(field)).controller!.text;

  testWidgets('request options stay collapsed, then show the stored values', (
    tester,
  ) async {
    await openEditor(tester, _NativeStore(), expand: false);
    expect(find.byKey(_extraBodyField), findsNothing);
    await tester.tap(
      find.byKey(const Key('provider-advanced-settings-toggle')),
    );
    await tester.pumpAndSettle();

    expect(textOf(tester, _extraBodyField), _storedBody);
    expect(textOf(tester, _timeoutField), '90');
    expect(textOf(tester, _maxRetriesField), '2');
    expect(find.textContaining('Stored encrypted'), findsOneWidget);
  });

  testWidgets('saving another field never wipes a stored extra body', (
    tester,
  ) async {
    final store = _NativeStore();
    await openEditor(tester, store);

    // The second save starts from a save result, which has no body text.
    await edit(tester, _nameField, 'First');
    await edit(tester, _nameField, 'Second');
    expect(store.saves, hasLength(2));
    for (final save in store.saves) {
      expect(save.containsKey('requestOptions'), isFalse);
    }

    await edit(tester, _timeoutField, '120');
    expect(store.saves.last['requestOptions'], {'timeoutSeconds': 120});
    expect(store.options['extraBody'], _storedBody);
    expect(textOf(tester, _extraBodyField), _storedBody);
  });

  testWidgets('an unreadable extra body is kept and explained', (tester) async {
    final store = _NativeStore(editorReturnsBody: false);
    await openEditor(tester, store);
    expect(find.textContaining('Could not load'), findsOneWidget);

    await edit(tester, _maxRetriesField, '0');
    expect(store.saves.single['requestOptions'], {'maxRetries': 0});
    expect(store.options['extraBody'], _storedBody);
  });

  testWidgets('changed options auto-save and blank fields clear them', (
    tester,
  ) async {
    final store = _NativeStore();
    await openEditor(tester, store);
    await edit(tester, _extraBodyField, ' {"top_k": 40} ');
    expect(store.saves.single['requestOptions'], {'extraBody': '{"top_k": 40}'});

    await edit(tester, _extraBodyField, '');
    expect(store.saves.last['requestOptions'], {'extraBody': null});
    await edit(tester, _timeoutField, '');
    expect(store.saves.last['requestOptions'], {'timeoutSeconds': null});
    expect(store.options, {
      'extraBody': null,
      'timeoutSeconds': null,
      'maxRetries': 2,
    });
  });

  testWidgets('a focused edit is saved when the page closes', (tester) async {
    final store = _NativeStore();
    await openEditor(tester, store);
    await tester.enterText(find.byKey(_timeoutField), '45');
    await tester.pump(const Duration(milliseconds: 700));
    expect(store.saves, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(store.saves.single['requestOptions'], {'timeoutSeconds': 45});
  });

  testWidgets('invalid options are explained and never sent', (tester) async {
    final store = _NativeStore();
    await openEditor(tester, store);

    await edit(tester, _extraBodyField, '{"api": "sk-private"');
    expect(
      find.text('Extra fields must be a valid JSON object'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('provider-save-button')));
    await tester.pumpAndSettle();
    expect(store.saves, isEmpty);
    expect(
      find.textContaining(
        'Request options：Extra fields must be a valid JSON object',
      ),
      findsOneWidget,
    );

    await edit(tester, _extraBodyField, '{"model": "x", "stream": true}');
    expect(
      find.text('These fields cannot be set here: model, stream'),
      findsOneWidget,
    );
    await edit(tester, _extraBodyField, _storedBody);
    await edit(tester, _timeoutField, '3601');
    expect(
      find.text('Timeout must be a whole number from 1 to 3600'),
      findsOneWidget,
    );
    await edit(tester, _timeoutField, '90');
    await edit(tester, _maxRetriesField, '6');
    expect(
      find.text('Maximum retries must be a whole number from 0 to 5'),
      findsOneWidget,
    );
    expect(store.saves, isEmpty);
    // Let the toast from the Save button finish.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('read-only profiles show disabled options', (tester) async {
    final store = _NativeStore(readOnly: true);
    await openEditor(tester, store);
    for (final key in [_extraBodyField, _timeoutField, _maxRetriesField]) {
      expect(tester.widget<TextField>(find.byKey(key)).enabled, isFalse);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(store.saves, isEmpty);
  });

  testWidgets('deleting the last provider clears its request options', (
    tester,
  ) async {
    final store = _NativeStore();
    await openEditor(tester, store, expand: false);
    final deleted = showDeleteProviderDialog(
      context: tester.element(find.byType(ModelProviderDetailPage)),
      profile: (await ModelProviderConfigService.listProfiles()).profiles.single,
      totalModelCount: 0,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('provider-confirm-delete-button')));
    await tester.pumpAndSettle();
    expect(await deleted, isTrue);
    expect(store.options.values, everyElement(isNull));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('request options are translated in every language', (
    tester,
  ) async {
    final labels = <String>{};
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = await AppLocalizations.delegate.load(
        Locale(locale.languageCode),
      );
      labels.add(l10n.modelProviderExtraBodyHelper);
      expect(l10n.modelProviderExtraBodyReserved('model'), contains('model'));
    }
    expect(labels, hasLength(4));
  });

  test('only the editor result carries the extra body text', () async {
    final store = _NativeStore();
    messenger.setMockMethodCallHandler(_channel, store.handle);
    final listed = (await ModelProviderConfigService.listProfiles())
        .profiles
        .single
        .requestOptions;
    expect(listed.extraBody, isNull);
    expect(listed.hasExtraBody, isTrue);
    expect(listed.timeoutSeconds, 90);
    final editing = await ModelProviderConfigService.setEditingProfile(
      'provider-1',
    );
    expect(editing.requestOptions.extraBody, _storedBody);
  });

  test('draft validation matches the native rules', () {
    final draft = RequestOptionsDraft();
    addTearDown(draft.dispose);
    bool valid(TextEditingController controller, String text) {
      controller.text = text;
      final result = draft.isValid;
      controller.clear();
      return result;
    }

    for (final text in ['', '{}', '{"a": null}', '{"nested": {"model": 1}}']) {
      expect(valid(draft.extraBodyController, text), isTrue, reason: text);
    }
    for (final text in [
      '[]',
      '1',
      '{"a": yes}',
      for (final key in [
        'model',
        'messages',
        'stream',
        'tools',
        'input',
        'instructions',
        'system',
      ])
        '{"$key": 1}',
    ]) {
      expect(valid(draft.extraBodyController, text), isFalse, reason: text);
    }
    for (final text in ['1', '3600']) {
      expect(valid(draft.timeoutController, text), isTrue, reason: text);
    }
    for (final text in ['0', '3601', '1.5', '-1', '0x10', '9' * 30]) {
      expect(valid(draft.timeoutController, text), isFalse, reason: text);
    }
    expect(valid(draft.maxRetriesController, '0'), isTrue);
    expect(valid(draft.maxRetriesController, '6'), isFalse);
    draft.extraBodyController.text = '{}';
    expect(draft.changes, isEmpty);
  });
}
