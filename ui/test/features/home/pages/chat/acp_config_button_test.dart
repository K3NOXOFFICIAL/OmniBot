import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/features/home/pages/chat/widgets/acp_config_button.dart';
import 'package:ui/features/home/pages/chat/widgets/acp_host_settings.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/chat_input_area.dart';
import 'package:ui/widgets/conversation_model_selector.dart';
import 'package:ui/widgets/provider_vendor_icon.dart';
import 'package:ui/widgets/settings_ui.dart';

void main() {
  setUp(() => LegacyTextLocalizer.setResolvedLocale(const Locale('zh')));
  tearDown(LegacyTextLocalizer.clearResolvedLocale);

  Future<void> pumpHostPanel(
    WidgetTester tester, {
    List<Map<String, dynamic>> options = const [],
    bool readOnly = false,
    bool withSelector = true,
    ValueChanged<AgentPermissionMode>? onPermission,
    ValueChanged<String>? onOpen,
    Size? size,
    double keyboard = 0,
  }) async {
    if (size != null) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
    }
    Future<void> open(String id) async => onOpen?.call(id);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: EdgeInsets.only(bottom: keyboard)),
          child: child!,
        ),
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Align(
            alignment: Alignment.topLeft,
            child: AcpConfigPanel(
              load: () async => {'sessionId': 's', 'configOptions': options},
              write: (_, _, _) async => {},
              readOnly: readOnly,
              configureModel: withSelector ? () => open('model') : null,
              hostSettings: AcpHostSettings(
                permissionMode: AgentPermissionMode.defaultMode,
                onPermissionModeChanged: (mode) async =>
                    onPermission?.call(mode),
                loadEnabledMcpCount: () async => 2,
                openContextLimit: () => open('context'),
                openMcpServers: () => open('mcp'),
                openProviders: () => open('providers'),
                openAgentSettings: () => open('agent'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder hostRow(String id) => find.byKey(ValueKey('acp-host-$id'));

  Map<String, dynamic> select(
    String id,
    String? category,
    List<String> values,
  ) => {
    'id': id,
    'name': 'Declared $id',
    'type': 'select',
    'category': ?category,
    'currentValue': values.first,
    'options': [
      for (final value in values) {'value': value, 'name': value},
    ],
  };

  Map<String, dynamic> effortResponse(String value) => {
    'sessionId': 's',
    'configOptions': [
      select('reasoning_effort', 'thought_level', ['low', 'high'])
        ..['currentValue'] = value,
    ],
  };

  Future<StateSetter> pumpEffortButton(
    WidgetTester tester, {
    required bool Function() running,
    required Future<Map<String, dynamic>> Function() load,
    required AcpConfigWriter write,
    Map<String, String> Function()? pending,
  }) async {
    LegacyTextLocalizer.setResolvedLocale(const Locale('en'));
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return AcpConfigButton(
                isRunning: running(),
                pendingValues: pending?.call() ?? const {},
                load: load,
                refresh: () async => throw StateError('refused while running'),
                write: write,
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('chat-acp-config-button')));
    await tester.pumpAndSettle();
    return update;
  }

  for (final (meta, note) in [
    (null, 'Applies from the next turn'),
    ({'omnibot/appliesFrom': 'next_step'}, 'Applies from the next step'),
  ]) {
    testWidgets('effort changes during a reply and says: $note', (
      tester,
    ) async {
      var running = true;
      var effort = 'low';
      var loads = 0;
      final update = await pumpEffortButton(
        tester,
        running: () => running,
        load: () async {
          loads++;
          return effortResponse(effort);
        },
        write: (_, id, value) async {
          expect(id, 'reasoning_effort');
          effort = value as String;
          return {...effortResponse(effort), '_meta': ?meta};
        },
      );
      final row = find.byKey(const ValueKey('acp-config-reasoning_effort'));
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('acp-config-reasoning_effort-value-high')),
      );
      await tester.pumpAndSettle();
      expect(effort, 'high');
      expect(find.descendant(of: row, matching: find.text('high')), findsOne);
      expect(find.text(note), findsOne);

      // The end of the reply keeps the popup open and reads the state again.
      update(() => running = false);
      await tester.pumpAndSettle();
      expect(find.byType(AcpConfigPanel), findsOne);
      expect(loads, 2);
      expect(find.text(note), findsNothing);
      expect(find.text('Running'), findsNothing);
    });
  }

  testWidgets('a waiting choice is shown until the reply ends', (tester) async {
    var pending = <String, String>{};
    late StateSetter update;
    update = await pumpEffortButton(
      tester,
      running: () => true,
      pending: () => pending,
      load: () async => effortResponse('low'),
      write: (_, id, value) async {
        update(() => pending = {id: value as String});
        return {'sessionId': 's'};
      },
    );
    final row = find.byKey(const ValueKey('acp-config-reasoning_effort'));
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('acp-config-reasoning_effort-value-high')),
    );
    await tester.pumpAndSettle();
    expect(find.descendant(of: row, matching: find.text('high')), findsOne);
    expect(find.text('Applies after this reply'), findsOne);
  });

  testWidgets('a failed read offers Reload and claims no effort default', (
    tester,
  ) async {
    LegacyTextLocalizer.setResolvedLocale(const Locale('en'));
    var fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AcpConfigPanel(
            load: () async =>
                fail ? throw StateError('offline') : effortResponse('high'),
            write: (_, _, _) async => {},
            hostSettings: const AcpHostSettings(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(hostRow('effort'), findsNothing);
    fail = false;
    await tester.tap(find.text('Reload'));
    await tester.pumpAndSettle();
    expect(find.text('high'), findsOne);
  });

  testWidgets('an Agent without options still gets every host setting', (
    tester,
  ) async {
    final opened = <String>[];
    await pumpHostPanel(tester, onOpen: opened.add);
    expect(
      find.text('This Agent exposes no configurable options'),
      findsNothing,
    );
    expect(find.text('Model default'), findsOneWidget);
    expect(find.text('Workspace write'), findsOneWidget);
    expect(find.text('2 enabled'), findsOneWidget);
    for (final id in ['model', 'context', 'mcp', 'providers']) {
      await tester.ensureVisible(hostRow(id));
      await tester.tap(hostRow(id));
    }
    await tester.ensureVisible(hostRow('agent-settings'));
    await tester.tap(hostRow('agent-settings'));
    expect(opened, ['model', 'context', 'mcp', 'providers', 'agent']);
  });

  testWidgets('a declared option replaces the host row of the same role', (
    tester,
  ) async {
    await pumpHostPanel(
      tester,
      options: [
        select('model', 'model', ['m1']),
        select('reasoning_effort', 'thought_level', ['low', 'high']),
        select('mode', 'mode', ['read_only', 'fullAccess']),
        select('context_window', null, ['200k']),
        select('custom', null, ['x']),
      ],
    );
    for (final id in ['model', 'effort', 'permissions', 'context']) {
      expect(hostRow(id), findsNothing, reason: id);
    }
    for (final id in ['mode', 'context_window', 'custom']) {
      expect(find.text('Declared $id'), findsOneWidget);
    }
  });

  testWidgets('build/plan modes keep the host permission row', (tester) async {
    await pumpHostPanel(
      tester,
      options: [
        select('mode', 'mode', ['build', 'plan']),
      ],
    );
    expect(find.text('Declared mode'), findsOneWidget);
    expect(hostRow('permissions'), findsOneWidget);
  });

  testWidgets('full access needs a second, explicit confirmation', (
    tester,
  ) async {
    final selected = <AgentPermissionMode>[];
    await pumpHostPanel(tester, onPermission: selected.add);
    await tester.tap(hostRow('permissions'));
    await tester.pumpAndSettle();
    expect(find.text('Runs everything without asking'), findsOneWidget);
    await tester.tap(hostRow('permission-fullAccess'));
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    await tester.tap(find.text('Allow full access'));
    await tester.pumpAndSettle();
    expect(selected, [AgentPermissionMode.fullAccess]);
    expect(find.text('Full access'), findsOneWidget);
  });

  testWidgets('permissions and model stay editable during a turn', (
    tester,
  ) async {
    final selected = <AgentPermissionMode>[];
    final opened = <String>[];
    await pumpHostPanel(
      tester,
      readOnly: true,
      onPermission: selected.add,
      onOpen: opened.add,
    );
    expect(find.text('Applies from the next turn'), findsNWidgets(2));
    await tester.tap(hostRow('model'));
    expect(opened, ['model']);
    await tester.tap(hostRow('permissions'));
    await tester.pumpAndSettle();
    await tester.tap(hostRow('permission-readOnly'));
    await tester.pumpAndSettle();
    expect(selected, [AgentPermissionMode.readOnly]);
  });

  testWidgets('the menu scrolls above the keyboard on a phone', (tester) async {
    await pumpHostPanel(tester, size: const Size(360, 640), keyboard: 300);
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(AcpConfigPanel)).height,
      lessThanOrEqualTo(340),
    );
    await tester.ensureVisible(hostRow('agent-settings'));
    await tester.pumpAndSettle();
    expect(hostRow('agent-settings').hitTestable(), findsOneWidget);
  });

  testWidgets('ACP model handoff waits for source return and runs only once', (
    tester,
  ) async {
    var opened = 0;
    final visibility = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AcpConfigButton(
            isRunning: false,
            load: () async => {
              'sessionId': 'existing-session',
              'configOptions': [
                {
                  'id': 'model',
                  'category': 'model',
                  'type': 'select',
                  'currentValue': 'old',
                  'options': [
                    {'value': 'old', 'name': 'Old model'},
                  ],
                },
              ],
            },
            write: (_, _, _) async => {},
            onVisibilityChanged: visibility.add,
            configureModel: (source) async {
              expect(source.mounted, isTrue);
              opened++;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-acp-config-button')));
    await tester.pumpAndSettle();
    expect(visibility, [true]);
    await tester.tap(find.byKey(const ValueKey('acp-config-model')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(opened, 0);
    expect(visibility, [true]);
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.byType(AcpConfigPanel), findsNothing);
    expect(visibility, [true, false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'compact label projects official selection without eager session loading',
    (tester) async {
      var loads = 0;
      var identity = 'conversation-a';
      String? label = 'provider/gpt-5.4';
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return AcpConfigButton(
                  modelLabel: label,
                  presentationIdentity: identity,
                  isRunning: false,
                  load: () async {
                    loads++;
                    return {
                      'sessionId': 'session-a',
                      'configOptions': [
                        {
                          'id': 'model',
                          'category': 'model',
                          'type': 'select',
                          'currentValue': 'server-model',
                          'options': [
                            {'value': 'server-model', 'name': 'Server model'},
                          ],
                        },
                      ],
                    };
                  },
                  write: (_, _, _) async => {},
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('gpt-5.4'), findsOneWidget);
      expect(loads, 0);
      await tester.tap(find.byKey(const ValueKey('chat-acp-config-button')));
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(find.text('Server model'), findsWidgets);
      update(() {
        identity = 'conversation-b';
        label = null;
      });
      await tester.pumpAndSettle();
      expect(find.byType(AcpConfigPanel), findsNothing);
      expect(find.text('Server model'), findsNothing);
      expect(find.text('Model'), findsOneWidget);
      expect(find.text('Auto'), findsNothing);
      expect(loads, 1);
    },
  );

  testWidgets(
    'header opens the existing hidden config owner and a conversation switch dismisses it',
    (tester) async {
      final configKey = GlobalKey<AcpConfigButtonState>();
      var identity = 1;
      var writes = 0;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Scaffold(
                body: Column(
                  children: [
                    Builder(
                      builder: (anchor) => TextButton(
                        onPressed: () => configKey.currentState!.open(
                          anchor,
                          preferBelow: true,
                        ),
                        child: const Text('Model menu'),
                      ),
                    ),
                    Offstage(
                      child: AcpConfigButton(
                        key: configKey,
                        presentationIdentity: identity,
                        isRunning: false,
                        load: () async => {
                          'sessionId': 'session-$identity',
                          'configOptions': [
                            {
                              'id': 'temperature',
                              'name': 'Temperature',
                              'type': 'select',
                              'currentValue': 'one',
                              'options': [
                                {'value': 'one', 'name': 'One'},
                              ],
                            },
                          ],
                        },
                        write: (_, _, _) async {
                          writes++;
                          return {};
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final owner = configKey.currentState;
      expect(owner, isNotNull);
      expect(
        find.byKey(const ValueKey('chat-acp-config-button')),
        findsNothing,
      );
      await tester.tap(find.text('Model menu'));
      await tester.pumpAndSettle();
      expect(find.byType(AcpConfigPanel), findsOneWidget);
      update(() => identity = 2);
      await tester.pumpAndSettle();
      expect(find.byType(AcpConfigPanel), findsNothing);
      expect(configKey.currentState, same(owner));
      expect(writes, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final readOnly in [false, true]) {
    testWidgets(
      'shared model selection uses configured connections (readOnly=$readOnly)',
      (tester) async {
        var opened = 0;
        var refreshed = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcpConfigPanel(
                readOnly: readOnly,
                load: () async => {
                  'sessionId': 'existing-session',
                  'configOptions': [
                    {
                      'id': 'model',
                      'category': 'model',
                      'name': 'Model',
                      'type': 'select',
                      'currentValue': 'old-model',
                      'options': [
                        {'value': 'old-model', 'name': 'Old model'},
                      ],
                    },
                  ],
                },
                refresh: () async {
                  refreshed++;
                  throw StateError('stale catalog');
                },
                configureModel: () async {
                  opened++;
                },
                write: (_, _, _) async =>
                    throw StateError('must use connection selection'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('acp-config-model')));
        await tester.pumpAndSettle();
        expect(opened, 1);
        expect(refreshed, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'incompatible setup offers model selection before a session exists',
    (tester) async {
      var opened = 0;
      var writes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcpConfigPanel(
              load: () async => throw StateError(
                'Claude Code requires an Anthropic-compatible Provider endpoint',
              ),
              configureModel: () async {
                opened++;
              },
              write: (session, id, value) async {
                writes++;
                return {};
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Choose model'), findsOneWidget);
      await tester.tap(find.text('Choose model'));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(writes, 0);
      expect(
        find.textContaining('Anthropic-compatible Provider endpoint'),
        findsNothing,
      );
    },
  );

  testWidgets('model options retain the original searchable icon card', (
    tester,
  ) async {
    final writes = <List<Object>>[];
    final model = <String, dynamic>{
      'id': 'vendor-model',
      'name': 'Model',
      'category': 'model',
      'type': 'select',
      'currentValue': 'gpt-4.1',
      'options': [
        {'value': 'gpt-4.1', 'name': 'GPT 4.1'},
        {'value': 'claude-sonnet-4', 'name': 'Claude Sonnet 4'},
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AcpConfigPanel(
            load: () async => {
              'sessionId': 'original-card',
              'configOptions': [model],
            },
            write: (session, id, value) async {
              writes.add([session, id, value]);
              return {
                'configOptions': [
                  {...model, 'currentValue': value},
                ],
              };
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('acp-config-vendor-model')));
    await tester.pumpAndSettle();
    final card = tester.widget<ConversationModelSelectorContent>(
      find.byType(ConversationModelSelectorContent),
    );
    expect(card.showVendorIcons, isTrue);
    expect(card.showSearchField, isTrue);
    expect(card.selectedValue, 'gpt-4.1');
    expect(find.byType(ProviderVendorIcon), findsNWidgets(2));
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'claude');
    await tester.pumpAndSettle();
    expect(find.text('GPT 4.1'), findsNothing);
    expect(find.text('Claude Sonnet 4'), findsOneWidget);
    await tester.tap(find.text('Claude Sonnet 4'));
    await tester.pumpAndSettle();
    expect(writes, [
      ['original-card', 'vendor-model', 'claude-sonnet-4'],
    ]);
    expect(
      find.byKey(const ValueKey('acp-reasoning-model-default')),
      findsOneWidget,
    );
    expect(find.text('Model default'), findsOneWidget);
  });

  for (final fails in [false, true]) {
    testWidgets('late load after leaving panel is ignored (failure=$fails)', (
      tester,
    ) async {
      final pending = Completer<Map<String, dynamic>>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcpConfigPanel(
              load: () => pending.future,
              write: (_, _, _) async => throw StateError('must not write'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(
        const MaterialApp(home: Text('Other conversation')),
      );
      if (fails) {
        pending.completeError(StateError('Old provider failed'));
      } else {
        pending.complete({'sessionId': 'old', 'configOptions': <Map>[]});
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Other conversation'), findsOneWidget);
      expect(find.textContaining('Old provider failed'), findsNothing);
    });
  }

  testWidgets(
    'slow model refresh cannot race a setting write after going back',
    (tester) async {
      final refresh = Completer<Map<String, dynamic>>();
      final response = <String, dynamic>{
        'sessionId': 'session-slow',
        'configOptions': [
          {
            'id': 'vendor-model',
            'name': 'Model',
            'category': 'model',
            'type': 'select',
            'currentValue': 'old',
            'options': <Map>[],
          },
          {
            'id': 'vendor-toggle',
            'name': 'Toggle',
            'type': 'boolean',
            'currentValue': false,
          },
        ],
      };
      var writes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcpConfigPanel(
              load: () async => response,
              refresh: () => refresh.future,
              write: (_, _, _) async {
                writes++;
                return response;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('acp-config-vendor-model')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('acp-config-back')));
      await tester.pump();
      expect(
        tester
            .widget<OmniSettingsSwitch>(find.byType(OmniSettingsSwitch))
            .enabled,
        isFalse,
      );
      await tester.tap(find.byType(OmniSettingsSwitch));
      await tester.pump();
      expect(writes, 0);
      refresh.complete(response);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OmniSettingsSwitch>(find.byType(OmniSettingsSwitch))
            .enabled,
        isTrue,
      );
    },
  );

  testWidgets(
    'initial load failure allows explicit reload without auto retry',
    (tester) async {
      var loads = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcpConfigPanel(
              load: () async {
                if (++loads == 1) throw StateError('Provider unavailable');
                return {'sessionId': 'recovered', 'configOptions': <Map>[]};
              },
              write: (_, _, _) async => {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(find.text('助手暂时无法完成操作，请重试。'), findsOneWidget);
      await tester.tap(find.text('Reload'));
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(find.text('助手暂时无法完成操作，请重试。'), findsNothing);
      expect(
        find.text('This Agent exposes no configurable options'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'first model click refreshes an empty catalog and displays the response',
    (tester) async {
      var refreshes = 0;
      final model = {
        'id': 'model',
        'name': 'Model',
        'category': 'model',
        'type': 'select',
        'currentValue': 'old',
        'options': <Map>[],
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcpConfigPanel(
              load: () async => {
                'sessionId': 's',
                'configOptions': [model],
              },
              refresh: () async {
                refreshes++;
                return {
                  'sessionId': 's',
                  'configOptions': [
                    {
                      ...model,
                      'options': [
                        {'value': 'fresh', 'name': 'Fresh provider model'},
                      ],
                    },
                  ],
                };
              },
              write: (_, _, _) async => {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('acp-config-model')));
      await tester.pumpAndSettle();
      expect(refreshes, 1);
      expect(find.text('Fresh provider model'), findsOneWidget);
    },
  );
  final effort = <String, dynamic>{
    'id': 'vendor_thought',
    'name': 'Vendor thought',
    'category': 'thought_level',
    'type': 'select',
    'currentValue': 'low',
    'options': [
      {'value': 'low', 'name': 'Low'},
      {'value': 'high', 'name': 'High'},
    ],
  };
  final toggle = <String, dynamic>{
    'id': 'vendor_experimental',
    'name': 'Experimental setting',
    'type': 'boolean',
    'currentValue': true,
  };
  test(
    'friendly labels preserve unknown names and original option identities',
    () {
      expect(acpConfigLabel(effort), '思考强度');
      expect(acpConfigLabel(toggle), 'Experimental setting');
      expect(effort['id'], 'vendor_thought');
      expect(acpConfigLabel(effort, english: true), 'Vendor thought');
    },
  );
  testWidgets(
    'all official options render and false is sent with original IDs',
    (tester) async {
      final writes = <List<Object>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcpConfigPanel(
              load: () async => {
                'sessionId': 'session-a',
                'configOptions': [effort, toggle],
              },
              write: (session, id, value) async {
                writes.add([session, id, value]);
                return {
                  'configOptions': [
                    effort,
                    {...toggle, 'currentValue': false},
                  ],
                };
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Vendor thought'), findsOneWidget);
      expect(find.text('Experimental setting'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('acp-config-vendor_experimental')),
      );
      await tester.pumpAndSettle();
      expect(writes, [
        ['session-a', 'vendor_experimental', false],
      ]);
      expect(
        tester
            .widget<OmniSettingsSwitch>(find.byType(OmniSettingsSwitch))
            .value,
        false,
      );
    },
  );
  testWidgets(
    'shared model card searches and saves the official session choice',
    (tester) async {
      final writes = <List<Object>>[];
      final model = <String, dynamic>{
        'id': 'model',
        'name': 'Model',
        'category': 'model',
        'type': 'select',
        'currentValue': 'model-0',
        'options': List.generate(
          8,
          (i) => {'value': 'model-$i', 'name': 'Model $i'},
        ),
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcpConfigPanel(
              load: () async => {
                'sessionId': 's-model',
                'configOptions': [model, effort],
              },
              write: (session, id, value) async {
                writes.add([session, id, value]);
                return {
                  'configOptions': [
                    {...model, 'currentValue': value},
                    effort,
                  ],
                };
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('acp-config-model')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'model-7');
      await tester.pumpAndSettle();
      expect(find.text('Model 0'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('acp-config-model-value-model-7')),
      );
      await tester.pumpAndSettle();
      expect(writes, [
        ['s-model', 'model', 'model-7'],
      ]);
      expect(find.text('Model 7'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('acp-config-vendor_thought')),
        findsOneWidget,
      );
    },
  );

  for (final running in [false, true]) {
    testWidgets(
      'opening model choices refreshes only while idle, effort stays readable (running=$running)',
      (tester) async {
        var refreshes = 0;
        final model = <String, dynamic>{
          'id': 'model',
          'name': 'Model',
          'category': 'model',
          'type': 'select',
          'currentValue': 'old',
          'options': [
            {'value': 'old', 'name': 'Old'},
          ],
        };
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcpConfigPanel(
                load: () async => {
                  'sessionId': 's',
                  'configOptions': [model, effort],
                },
                refresh: () async {
                  refreshes++;
                  return {
                    'sessionId': 's',
                    'configOptions': [
                      {
                        ...model,
                        'options': [
                          {'value': 'fresh', 'name': 'Fresh'},
                        ],
                      },
                      effort,
                    ],
                  };
                },
                write: (_, _, _) async => throw StateError('must not write'),
                readOnly: running,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.byKey(const ValueKey('acp-config-model')));
          await tester.pumpAndSettle();
          expect(find.text('Fresh'), running ? findsNothing : findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('acp-config-back')));
          await tester.pumpAndSettle();
        }
        expect(refreshes, running ? 0 : 2);
        await tester.tap(
          find.byKey(const ValueKey('acp-config-vendor_thought')),
        );
        await tester.pumpAndSettle();
        expect(find.text('high'), findsOneWidget);
      },
    );
  }

  testWidgets('select rejection restores the official value', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: const [Locale('en'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: AcpConfigPanel(
            load: () async => {
              'sessionId': 'session-a',
              'configOptions': [effort],
            },
            write: (_, id, value) async {
              expect(id, 'vendor_thought');
              expect(value, 'high');
              throw StateError('Rejected');
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('acp-config-vendor_thought')));
    await tester.pumpAndSettle();
    expect(find.text('思考强度'), findsOneWidget);
    await tester.tap(find.text('high').last);
    await tester.pumpAndSettle();
    expect(find.text('low'), findsOneWidget);
    expect(find.text('助手暂时无法完成操作，请重试。'), findsOneWidget);
  });

  testWidgets('failed writes retain server value and do not claim success', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AcpConfigPanel(
            load: () async => {
              'sessionId': 'session-a',
              'configOptions': [toggle],
            },
            write: (_, _, _) async =>
                throw StateError('Provider rejected this option'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(OmniSettingsSwitch));
    await tester.pumpAndSettle();
    expect(
      tester.widget<OmniSettingsSwitch>(find.byType(OmniSettingsSwitch)).value,
      true,
    );
    expect(find.text('助手暂时无法完成操作，请重试。'), findsOneWidget);
  });
  testWidgets('active turns expose options without allowing mutation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AcpConfigPanel(
            readOnly: true,
            load: () async => {
              'sessionId': 'session-a',
              'configOptions': [toggle],
            },
            write: (_, _, _) async => throw StateError('Must not write'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<OmniSettingsSwitch>(find.byType(OmniSettingsSwitch))
          .enabled,
      isFalse,
    );
  });
}
