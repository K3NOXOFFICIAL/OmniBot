import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/pages/settings/personalization/personalization_profile_editor.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_personalization.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/settings_ui.dart';

/// The collapsible override of one Agent.
class PersonalizationOverrideCard extends StatefulWidget {
  const PersonalizationOverrideCard({
    super.key,
    required this.agentId,
    required this.name,
    required this.profile,
    required this.canAdd,
    required this.onChanged,
  });

  final String agentId;
  final String name;
  final PersonalizationProfile profile;

  /// False when the override limit is reached.
  final bool canAdd;
  final ValueChanged<PersonalizationProfile> onChanged;

  @override
  State<PersonalizationOverrideCard> createState() =>
      _PersonalizationOverrideCardState();
}

class _PersonalizationOverrideCardState
    extends State<PersonalizationOverrideCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    final customized = !widget.profile.isEmpty;
    final available = customized || widget.canAdd;
    final expanded = _expanded && available;
    return OmniSettingsCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: ValueKey('personalization-agent-${widget.agentId}'),
            enabled: available,
            onTap: () => setState(() => _expanded = !_expanded),
            title: Text(
              widget.name,
              style: TextStyle(fontSize: 14.5, color: palette.textPrimary),
            ),
            subtitle: Text(
              customized
                  ? l10n.personalizationOverrideActive
                  : l10n.personalizationUseGlobal,
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
            trailing: Icon(
              expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
              size: 18,
              color: palette.textSecondary,
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PersonalizationProfileEditor(
                    id: widget.agentId,
                    profile: widget.profile,
                    isOverride: true,
                    onChanged: widget.onChanged,
                  ),
                  if (customized)
                    TextButton(
                      onPressed: () =>
                          widget.onChanged(const PersonalizationProfile()),
                      child: Text(l10n.personalizationOverrideClear),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
