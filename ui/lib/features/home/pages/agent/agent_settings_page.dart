import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/agent/agent_settings_catalog.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/omni_adaptive_layout.dart';
import 'package:ui/widgets/settings_detail_sheet.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Typed rows for the settings file of one Agent.
class AgentSettingsPage extends StatefulWidget {
  const AgentSettingsPage({super.key, required this.agentId});

  final String agentId;

  @override
  State<AgentSettingsPage> createState() => _AgentSettingsPageState();
}

class _AgentSettingsPageState extends State<AgentSettingsPage> {
  AgentSettingsCatalog? _catalog;
  Map<String, dynamic>? _values;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _english =>
      Localizations.localeOf(context).languageCode.toLowerCase() != 'zh';

  String _text(String zh, String en) => _english ? en : zh;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await AgentRuntimeService.readAgentConfig(widget.agentId);
      if (mounted) setState(() => _apply(config));
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _text('无法读取设置。', 'The settings could not be read.');
      });
    }
  }

  void _apply(Map<String, dynamic> config) {
    _loading = false;
    _values = null;
    _error = null;
    _catalog = agentSettingsForKind(config['kind']?.toString() ?? '');
    if (_catalog == null) {
      _error = _text('此 Agent 没有设置菜单。', 'This Agent has no settings menu.');
      return;
    }
    try {
      final content = config['content']?.toString() ?? '';
      _values = Map<String, dynamic>.from(
        jsonDecode(content.trim().isEmpty ? '{}' : content) as Map,
      );
    } catch (_) {
      // The parser message can quote file content, so it is not shown.
      _error = _text(
        '配置文件无效，未作任何更改。请先在原始编辑器中修复。',
        'The settings file is not valid. Nothing was changed. Repair it in the raw editor first.',
      );
    }
  }

  Future<bool> _change(AgentSetting setting, Object? value) async {
    if (_saving) return false;
    final risk = setting.riskOf(setting.valueIn(_values!), value);
    if (risk != null) {
      final confirmed = await showCustomConfirmDialog(
        context,
        title: _text('降低保护？', 'Weaken protection?'),
        content: '${setting.title.of(_english)}: ${risk.of(_english)}',
        cancelText: _text('取消', 'Cancel'),
        confirmText: _text('仍然更改', 'Change anyway'),
      );
      if (confirmed != true || !mounted) return false;
    }
    setState(() => _saving = true);
    try {
      final config = await AgentRuntimeService.writeAgentSetting(
        widget.agentId,
        setting.path,
        value,
      );
      if (mounted) setState(() => _apply(config));
      return true;
    } on PlatformException {
      if (mounted) {
        showToast(
          _text('未能保存设置。', 'The setting was not saved.'),
          type: ToastType.error,
        );
        await _load();
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit(AgentSetting setting, Object? value) =>
      showSettingsDetailSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _SettingEditor(
          setting: setting,
          value: value,
          english: _english,
          onSave: (next) => _change(setting, next),
        ),
      );

  void _openRawEditor() => GoRouterManager.push(
    '/home/agent_config/${Uri.encodeComponent(widget.agentId)}',
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.omniPalette.pageBackground,
    appBar: CommonAppBar(title: _text('设置', 'Settings'), primary: true),
    body: OmniContentWidth(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: edgeToEdgeScrollPadding(
                context,
                const EdgeInsets.fromLTRB(22, 12, 22, 32),
              ),
              children: _error != null ? _buildError() : _buildGroups(),
            ),
    ),
  );

  List<Widget> _buildError() => [
    OmniSettingsCard(child: Text(_error!)),
    const SizedBox(height: 14),
    OmniSettingsGroup(
      children: [
        OmniSettingsTile(
          tileKey: const Key('agent-settings-raw'),
          icon: LucideIcons.fileText,
          title: _text('打开原始编辑器', 'Open the raw editor'),
          translateText: false,
          onTap: _openRawEditor,
        ),
      ],
    ),
  ];

  List<Widget> _buildGroups() {
    final values = _values!;
    return [
      OmniSettingsCard(
        child: Text(
          _text(
            '更改将在下一个会话生效。项目自身的设置优先。',
            'Changes apply to the next session. Settings of a project win over these.',
          ),
          style: TextStyle(
            fontSize: 13,
            height: 1.45,
            color: context.omniPalette.textSecondary,
          ),
        ),
      ),
      for (final group in _catalog!.groups) ...[
        const SizedBox(height: 22),
        OmniSettingsGroup(
          title: group.title.of(_english),
          translateTitle: false,
          dividerIndent: 18,
          children: [
            for (final setting in group.settings)
              _buildRow(setting, setting.valueIn(values)),
          ],
        ),
      ],
      const SizedBox(height: 22),
      OmniSettingsGroup(
        title: _text('由应用管理', 'Managed by the app'),
        translateTitle: false,
        dividerIndent: 18,
        children: [
          for (final managed in _catalog!.managed)
            OmniSettingsTile(
              title: managed.title.of(_english),
              subtitle: managed.description.of(_english),
              trailingText: managed.keys.any((key) => values[key] != null)
                  ? _text('已设置', 'Set')
                  : _text('未设置', 'Not set'),
              translateText: false,
              onTap: _openRawEditor,
            ),
        ],
      ),
    ];
  }

  Widget _buildRow(AgentSetting setting, Object? value) {
    final known = value == null || setting.accepts(value);
    return OmniSettingsTile(
      tileKey: Key('agent-setting-${setting.key}'),
      title: setting.title.of(_english),
      subtitle:
          "${setting.description.of(_english)}\n"
          '${_text('默认', 'Default')}: ${_label(setting, null)}',
      translateText: false,
      onTap:
          known &&
              (setting.type == AgentSettingType.number ||
                  setting.type == AgentSettingType.text)
          ? () => _edit(setting, value)
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            IconButton(
              key: Key('agent-setting-reset-${setting.key}'),
              tooltip: _text('恢复默认', 'Reset to default'),
              icon: const Icon(LucideIcons.rotateCcw, size: 16),
              onPressed: _saving ? null : () => _change(setting, null),
            ),
          if (!known)
            Text(_text('自定义', 'Custom'))
          else
            _buildControl(setting, value),
        ],
      ),
    );
  }

  Widget _buildControl(AgentSetting setting, Object? value) {
    final unset = _text('默认', 'Default');
    switch (setting.type) {
      case AgentSettingType.toggle:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value == null) ...[Text(unset), const SizedBox(width: 8)],
            OmniSettingsSwitch(
              value: (value ?? setting.defaultValue) == true,
              enabled: !_saving,
              onToggle: (next) => _change(setting, next),
            ),
          ],
        );
      case AgentSettingType.choice:
        final stored = value as String?;
        return OmniSettingsDropdown<String>(
          dropdownKey: Key('agent-setting-choice-${setting.key}'),
          value: stored ?? '',
          options: [
            OmniSettingsOption(value: '', label: unset),
            for (final choice in {
              ...setting.choices.keys,
              if (stored != null && stored.isNotEmpty) stored,
            })
              OmniSettingsOption(value: choice, label: _label(setting, choice)),
          ],
          onChanged: _saving
              ? (_) {}
              : (next) {
                  final chosen = next == '' ? null : next;
                  if (chosen != stored) _change(setting, chosen);
                },
        );
      case AgentSettingType.number:
      case AgentSettingType.text:
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 130),
          child: Text(
            value == null ? unset : _label(setting, value),
            overflow: TextOverflow.ellipsis,
          ),
        );
    }
  }

  /// The words for a value; null stands for what the Agent does by default.
  String _label(AgentSetting setting, Object? value) {
    final shown = value ?? setting.defaultValue;
    return switch (shown) {
      null => _text('由 Agent 决定', 'the Agent decides'),
      true => _text('开', 'On'),
      false => _text('关', 'Off'),
      '' => _text('空', 'Empty'),
      _ => setting.choices[shown]?.of(_english) ?? '$shown',
    };
  }
}

class _SettingEditor extends StatefulWidget {
  const _SettingEditor({
    required this.setting,
    required this.value,
    required this.english,
    required this.onSave,
  });

  final AgentSetting setting;
  final Object? value;
  final bool english;
  final Future<bool> Function(Object value) onSave;

  @override
  State<_SettingEditor> createState() => _SettingEditorState();
}

class _SettingEditorState extends State<_SettingEditor> {
  late final _entry = TextEditingController(text: '${widget.value ?? ''}');
  bool _saving = false;

  bool get _isNumber => widget.setting.type == AgentSettingType.number;

  Object? get _value {
    if (!_isNumber) return _entry.text;
    final number = int.tryParse(_entry.text);
    return number == null || number < (widget.setting.min ?? 0) ? null : number;
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  Future<void> _save(Object value) async {
    setState(() => _saving = true);
    final saved = await widget.onSave(value);
    if (!mounted) return;
    if (saved) return Navigator.of(context).pop();
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final value = _value;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          22,
          22,
          22 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.setting.title.of(widget.english)),
            const SizedBox(height: 14),
            TextField(
              key: const Key('agent-setting-entry'),
              controller: _entry,
              keyboardType: _isNumber
                  ? TextInputType.number
                  : TextInputType.multiline,
              minLines: 1,
              maxLines: _isNumber ? 1 : 5,
              inputFormatters: [
                if (_isNumber) ...[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(9),
                ],
              ],
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('agent-setting-save'),
              onPressed: _saving || value == null ? null : () => _save(value),
              child: Text(widget.english ? 'Save' : '保存'),
            ),
          ],
        ),
      ),
    );
  }
}
