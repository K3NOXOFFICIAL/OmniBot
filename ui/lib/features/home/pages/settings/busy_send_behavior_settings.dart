import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/services/chat_send_behavior.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/settings_ui.dart';

/// The default for send while an agent works, and one override per agent.
class BusySendBehaviorSettings extends StatefulWidget {
  const BusySendBehaviorSettings({super.key});

  @override
  State<BusySendBehaviorSettings> createState() =>
      _BusySendBehaviorSettingsState();
}

class _BusySendBehaviorSettingsState extends State<BusySendBehaviorSettings> {
  // The dropdown reports a dismissed menu as null, so it needs a real value.
  static const String _followDefault = '';

  List<AcpAgentProfile> _agents = const [];

  @override
  void initState() {
    super.initState();
    _loadAgents();
  }

  Future<void> _loadAgents() async {
    try {
      final catalog = await AgentRuntimeService.listAgents();
      if (!mounted) return;
      setState(() => _agents = catalog.agents);
    } catch (e) {
      debugPrint('Error loading agents for send behavior: $e');
    }
  }

  Future<void> _save(Future<bool> write) async {
    final saved = await write;
    if (!mounted) return;
    if (!saved) {
      showToast(context.l10n.settingsSaveFailed, type: ToastType.error);
      return;
    }
    setState(() {});
  }

  List<OmniSettingsOption<String>> _options() => [
    for (final behavior in ChatBusySendBehavior.values)
      OmniSettingsOption(
        value: behavior.storageValue,
        label: behavior.label(context.l10n),
        subtitle: behavior.description(context.l10n),
      ),
  ];

  Widget _dropdown({
    required String key,
    required String value,
    required List<OmniSettingsOption<String>> options,
    required ValueChanged<String> onChanged,
  }) => OmniSettingsDropdown<String>(
    key: ValueKey(key),
    value: value,
    maxWidth: 164,
    menuMinWidth: 260,
    options: options,
    onChanged: (value) {
      if (value != null) onChanged(value);
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = ChatSendBehaviorSettings.defaultBehavior;
    return OmniSettingsGroup(
      children: [
        OmniSettingsTile(
          icon: LucideIcons.send,
          title: l10n.settingsBusySendTitle,
          subtitle: current.description(l10n),
          translateText: false,
          trailing: _dropdown(
            key: 'busy-send-default',
            value: current.storageValue,
            options: _options(),
            onChanged: (value) => _save(
              ChatSendBehaviorSettings.setDefaultBehavior(
                ChatBusySendBehavior.fromStorage(value)!,
              ),
            ),
          ),
        ),
        for (final agent in _agents)
          OmniSettingsTile(
            icon: LucideIcons.bot,
            title: agent.name,
            translateText: false,
            trailing: _dropdown(
              key: 'busy-send-agent-${agent.id}',
              value:
                  ChatSendBehaviorSettings.overrideFor(agent.id)
                      ?.storageValue ??
                  _followDefault,
              options: [
                OmniSettingsOption(
                  value: _followDefault,
                  label: l10n.settingsBusySendFollowDefault,
                ),
                ..._options(),
              ],
              onChanged: (value) => _save(
                ChatSendBehaviorSettings.setOverride(
                  agent.id,
                  ChatBusySendBehavior.fromStorage(value),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
