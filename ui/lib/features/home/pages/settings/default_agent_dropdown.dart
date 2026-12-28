import 'package:flutter/material.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/services/default_agent_settings.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Chooses the agent that new chats and the home screen start with.
class DefaultAgentDropdown extends StatefulWidget {
  const DefaultAgentDropdown({super.key});

  @override
  State<DefaultAgentDropdown> createState() => _DefaultAgentDropdownState();
}

class _DefaultAgentDropdownState extends State<DefaultAgentDropdown> {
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
      setState(
        () => _agents = [
          for (final agent in catalog.agents)
            if (agent.enabled &&
                agent.installed == true &&
                agent.id != DefaultAgentSettings.builtInAgentId)
              agent,
        ],
      );
    } catch (error) {
      debugPrint('Error loading agents for the default agent: $error');
    }
  }

  Future<void> _save(String? id) async {
    if (id == null) return;
    final name = _agents.where((agent) => agent.id == id).firstOrNull?.name;
    final saved = await DefaultAgentSettings.save(id, name: name);
    if (!mounted) return;
    if (!saved) {
      showToast(context.l10n.settingsSaveFailed, type: ToastType.error);
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = DefaultAgentSettings.id;
    final options = [
      OmniSettingsOption(
        value: DefaultAgentSettings.builtInAgentId,
        label: l10n.settingsDefaultAgentBuiltIn,
      ),
      for (final agent in _agents)
        OmniSettingsOption(value: agent.id, label: agent.name),
      OmniSettingsOption(
        value: DefaultAgentSettings.pureChatId,
        label: l10n.settingsDefaultAgentPureChat,
      ),
    ];
    return OmniSettingsDropdown<String>(
      dropdownKey: const ValueKey('default-agent'),
      value: current,
      // An agent that is not installed now still shows its name.
      selectedLabel: options.any((option) => option.value == current)
          ? null
          : DefaultAgentSettings.name ?? current,
      maxWidth: 164,
      menuMinWidth: 188,
      options: options,
      onChanged: _save,
    );
  }
}
