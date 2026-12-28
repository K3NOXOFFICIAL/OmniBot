import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/services/device_service.dart';
import 'package:ui/services/performance_overlay_service.dart';
import 'package:ui/services/runtime_tunables_service.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Builds the text from allowlisted fields only. Never pass a whole agent
/// profile or message through here: commands, arguments, environment, check
/// errors, custom agent names and URLs stay out by construction.
String buildDiagnosticsText({
  required String? appVersion,
  required String buildMode,
  required List<AcpAgentProfile>? agents,
  required List<RuntimeTunable> tunables,
}) {
  final builtIn = [
    for (final agent in agents ?? const <AcpAgentProfile>[])
      if (agent.builtIn) agent,
  ];
  final changed = [
    for (final tunable in tunables)
      if (tunable.changed) tunable,
  ];
  return [
    'App version: ${appVersion ?? 'unknown'}',
    'Build mode: $buildMode',
    if (agents == null)
      'Built-in agents: unavailable'
    else ...[
      'Built-in agents:',
      for (final agent in builtIn)
        '- ${agent.id}: ${agent.packageVersion?.installedVersion ?? 'unknown'}',
      'Custom agents: ${agents.length - builtIn.length}',
    ],
    if (changed.isEmpty)
      'Changed settings: none'
    else ...[
      'Changed settings:',
      for (final tunable in changed) '- ${tunable.key}: ${tunable.value}',
    ],
  ].join('\n');
}

String get _buildMode => kReleaseMode
    ? 'release'
    : kProfileMode
    ? 'profile'
    : 'debug';

/// The last block of the Advanced page: copyable diagnostics and a
/// performance overlay switch that lasts for this session only.
class AdvancedDiagnosticsBlock extends StatelessWidget {
  const AdvancedDiagnosticsBlock({super.key, required this.tunables});

  final List<RuntimeTunable> tunables;

  Future<void> _copy(BuildContext context) async {
    final copied = context.l10n.diagnosticsCopied;
    String? version;
    List<AcpAgentProfile>? agents;
    try {
      version = (await DeviceService.getAppVersion())?['versionName']
          ?.toString();
    } catch (error) {
      debugPrint('Diagnostics: no app version: $error');
    }
    try {
      agents = (await AgentRuntimeService.listAgents()).agents;
    } catch (error) {
      debugPrint('Diagnostics: no agent list: $error');
    }
    await Clipboard.setData(
      ClipboardData(
        text: buildDiagnosticsText(
          appVersion: version,
          buildMode: _buildMode,
          agents: agents,
          tunables: tunables,
        ),
      ),
    );
    showToast(copied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return OmniSettingsGroup(
      children: [
        OmniSettingsTile(
          key: const ValueKey('diagnostics-copy'),
          icon: LucideIcons.copy,
          title: l10n.diagnosticsCopy,
          onTap: () => _copy(context),
          translateText: false,
        ),
        ValueListenableBuilder<bool>(
          valueListenable: performanceOverlayNotifier,
          builder: (_, shown, _) => OmniSettingsTile(
            key: const ValueKey('diagnostics-overlay'),
            icon: LucideIcons.gauge,
            title: l10n.diagnosticsOverlay,
            subtitle: l10n.diagnosticsOverlayHint,
            translateText: false,
            onTap: () => performanceOverlayNotifier.value = !shown,
            trailing: OmniSettingsSwitch(
              value: shown,
              onToggle: (next) => performanceOverlayNotifier.value = next,
            ),
          ),
        ),
      ],
    );
  }
}
