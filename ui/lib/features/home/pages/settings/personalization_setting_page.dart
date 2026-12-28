import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/settings/personalization/personalization_override_card.dart';
import 'package:ui/features/home/pages/settings/personalization/personalization_profile_editor.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_personalization.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/services/workspace_memory_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/flclash/page_activity.dart';
import 'package:ui/widgets/omni_adaptive_layout.dart';
import 'package:ui/widgets/settings_section_title.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Personality and custom instructions for all Agents, with overrides.
class PersonalizationSettingPage extends StatefulWidget {
  const PersonalizationSettingPage({super.key});

  @override
  State<PersonalizationSettingPage> createState() =>
      _PersonalizationSettingPageState();
}

class _PersonalizationSettingPageState extends State<PersonalizationSettingPage>
    with FlClashPageLoadMixin {
  /// Null until the stored value is known, so a failed load cannot overwrite it.
  AgentPersonalization? _saved;
  AgentPersonalization _draft = const AgentPersonalization();
  Map<String, String> _agentNames = const {};
  bool _loadFailed = false;
  bool _agentsFailed = false;
  bool _saving = false;
  bool _saveFailed = false;

  bool get _dirty => _saved != null && _draft.encode() != _saved!.encode();

  @override
  void initState() {
    super.initState();
    _load();
    _loadAgents();
  }

  Future<void> _load() async {
    if (!await waitForPageReady() || !mounted) return;
    setState(() => _loadFailed = false);
    try {
      final saved = await WorkspaceMemoryService.getAgentPersonalization();
      if (!await waitForPageReady() || !mounted) return;
      setState(() => _saved = _draft = saved);
    } catch (e) {
      debugPrint('Load personalization failed: $e');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _loadAgents() async {
    if (!await waitForPageReady() || !mounted) return;
    try {
      final catalog = await AgentRuntimeService.listAgents();
      if (!await waitForPageReady() || !mounted) return;
      setState(() {
        _agentNames = {
          for (final agent in catalog.agents)
            if (agent.enabled && agent.installed != false)
              agent.id: agent.name.isEmpty ? agent.id : agent.name,
        };
      });
    } catch (e) {
      debugPrint('Load agents for personalization failed: $e');
      if (mounted) setState(() => _agentsFailed = true);
    }
  }

  void _edit(AgentPersonalization next) => setState(() {
    _draft = next;
    _saveFailed = false;
  });

  Future<void> _save() async {
    final sent = _draft;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      final saved = await WorkspaceMemoryService.saveAgentPersonalization(sent);
      if (!mounted) return;
      setState(() {
        _saved = saved;
        // Keep what the user typed while the save was running.
        if (identical(_draft, sent)) _draft = saved;
      });
      showToast(context.l10n.personalizationSaved, type: ToastType.success);
    } catch (e) {
      debugPrint('Save personalization failed: $e');
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _close() async {
    if (_dirty) {
      final l10n = context.l10n;
      final discard = await AppDialog.confirm(
        context,
        title: l10n.personalizationUnsavedTitle,
        content: l10n.personalizationUnsavedBody,
        cancelText: l10n.personalizationKeepEditing,
        confirmText: l10n.personalizationDiscard,
      );
      if (discard != true || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: context.omniPalette.pageBackground,
        appBar: CommonAppBar(
          title: context.l10n.personalizationTitle,
          primary: true,
          frostedBackdrop: true,
          onBackPressed: _close,
        ),
        body: Builder(
          builder: (bodyContext) => OmniContentWidth(
            child: _saved == null
                ? _buildPending()
                : Column(
                    children: [
                      Expanded(child: _buildSettings(bodyContext)),
                      _buildSaveBar(),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildPending() => Center(
    child: _loadFailed
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.l10n.personalizationLoadFailed),
              TextButton(
                onPressed: _load,
                child: Text(context.l10n.personalizationRetry),
              ),
            ],
          )
        : const CircularProgressIndicator(),
  );

  Widget _buildSettings(BuildContext bodyContext) {
    final l10n = context.l10n;
    final canAdd = _draft.overrideCount < AgentPersonalization.maxOverrides;
    // An override of a removed Agent stays listed, so it can be cleared.
    final names = {
      ..._agentNames,
      for (final id in _draft.overrides.keys)
        if (!_agentNames.containsKey(id)) id: id,
    };
    return ListView(
      padding: edgeToEdgeScrollPadding(
        bodyContext,
        const EdgeInsets.fromLTRB(22, 12, 22, 24),
        includeTop: true,
      ),
      children: [
        _buildNote(l10n.personalizationAppliesNote),
        const SizedBox(height: 14),
        SettingsSectionTitle(label: l10n.personalizationGlobalSection),
        OmniSettingsCard(
          padding: const EdgeInsets.all(16),
          child: PersonalizationProfileEditor(
            id: 'global',
            profile: _draft.global,
            onChanged: (profile) => _edit(_draft.withGlobal(profile)),
          ),
        ),
        const SizedBox(height: 22),
        OmniSettingsCard(
          child: OmniSettingsTile(
            icon: LucideIcons.thumbsUp,
            title: l10n.agentFeedbackTitle,
            translateText: false,
            onTap: () => GoRouterManager.push('/home/agent_feedback'),
          ),
        ),
        const SizedBox(height: 22),
        SettingsSectionTitle(label: l10n.personalizationOverridesSection),
        _buildNote(
          canAdd
              ? l10n.personalizationOverridesNote
              : l10n.personalizationOverrideLimit(
                  AgentPersonalization.maxOverrides,
                ),
        ),
        if (_agentsFailed) _buildNote(l10n.personalizationAgentsLoadFailed),
        for (final MapEntry(key: id, value: name) in names.entries)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: PersonalizationOverrideCard(
              key: ValueKey(id),
              agentId: id,
              name: name,
              profile: _draft.overrides[id] ?? const PersonalizationProfile(),
              canAdd: canAdd,
              onChanged: (profile) => _edit(_draft.withOverride(id, profile)),
            ),
          ),
      ],
    );
  }

  Widget _buildNote(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 12,
      height: 1.48,
      color: context.omniPalette.textSecondary,
    ),
  );

  Widget _buildSaveBar() {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _saveFailed ? l10n.personalizationSaveFailed : '',
                style: TextStyle(fontSize: 12.5, color: colors.error),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              key: const Key('personalization-save'),
              onPressed: _dirty && !_saving && _draft.withinLimits
                  ? _save
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.omniPalette.accentPrimary,
                foregroundColor: colors.onPrimary,
                elevation: 0,
                minimumSize: const Size(84, 38),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(l10n.personalizationSave),
            ),
          ],
        ),
      ),
    );
  }
}
