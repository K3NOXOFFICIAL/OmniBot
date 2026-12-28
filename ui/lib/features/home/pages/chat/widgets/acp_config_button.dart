import 'dart:async';

import 'package:ui/widgets/flclash/popup.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ui/widgets/omni_menu.dart';
import 'package:ui/widgets/settings_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/widgets/glass_popup.dart';
import 'package:ui/widgets/conversation_model_selector.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/features/home/pages/chat/widgets/acp_host_settings.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/chat_input_area.dart'
    show AgentPermissionMode;

/// Labels are presentation only; IDs, values and types remain ACP-owned.
String acpConfigLabel(Map<String, dynamic> option, {bool english = false}) {
  final name = option['name']?.toString() ?? option['id'].toString();
  if (english) return name;
  final category = option['category'];
  if (category == 'thought_level') return '思考强度';
  if (category == 'model') return '模型';
  if (category == 'mode') return '运行模式';
  return const <String, String>{
        'reasoning_effort': '思考强度',
        'thinking_budget': '思考预算',
        'enable_thinking': '启用思考',
        'temperature': '回答随机性',
        'top_p': '采样范围',
        'max_tokens': '最大输出长度',
        'max_output_tokens': '最大输出长度',
        'max_completion_tokens': '最大输出长度',
        'model': '模型',
        'mode': '运行模式',
        'approval_policy': '操作确认方式',
        'sandbox_mode': '执行权限',
        'collaboration_mode': '协作模式',
      }[option['id']] ??
      name;
}

List<Map<String, dynamic>> acpConfigOptions(Map<String, dynamic> response) =>
    (response['configOptions'] as List? ?? const [])
        .whereType<Map>()
        .map((option) => Map<String, dynamic>.from(option))
        .toList();

typedef AcpConfigWriter = Future<Map<String, dynamic>> Function(
  String sessionId,
  String configId,
  Object value,
);

class AcpConfigButton extends StatefulWidget {
  const AcpConfigButton({
    super.key,
    required this.load,
    this.refresh,
    required this.write,
    required this.isRunning,
    this.onVisibilityChanged,
    this.configureModel,
    this.presentationIdentity,
    this.modelLabel,
    this.hostSettings,
    this.pendingValues = const {},
  });
  final Future<Map<String, dynamic>> Function() load;
  final Future<Map<String, dynamic>> Function()? refresh;
  final AcpConfigWriter write;
  final bool isRunning;
  final ValueChanged<bool>? onVisibilityChanged;
  final Future<void> Function(BuildContext anchorContext)? configureModel;
  final Object? presentationIdentity;

  /// Actual selection supplied by the conversation/runtime owner. An absent
  /// value is shown as “Model”, never as an invented automatic selection.
  final String? modelLabel;
  final AcpHostSettings? hostSettings;

  /// Choices by option id that wait for the running reply to end.
  final Map<String, String> pendingValues;

  @override
  State<AcpConfigButton> createState() => AcpConfigButtonState();
}

class AcpConfigButtonState extends State<AcpConfigButton> {
  OverlayGlassPopupHandle<void>? _popup;

  /// The popup lives in an overlay, so a rebuild of this button does not reach
  /// it on its own.
  final ValueNotifier<int> _popupRevision = ValueNotifier(0);
  String? _returnedModelLabel;
  bool _openingSharedSelector = false;

  Future<Map<String, dynamic>> _projectConfigResponse(
    Future<Map<String, dynamic>> response,
    Object? identity,
  ) async {
    final result = await response;
    if (!mounted || identity != widget.presentationIdentity) return result;
    for (final option in acpConfigOptions(result)) {
      if (option['category'] != 'model' && option['id'] != 'model') continue;
      final value = option['currentValue']?.toString().trim() ?? '';
      if (value.isEmpty) continue;
      final choices = <Map>[];
      for (final item
          in (option['options'] as List? ?? const []).whereType<Map>()) {
        if (item['options'] is List) {
          choices.addAll((item['options'] as List).whereType<Map>());
        } else {
          choices.add(item);
        }
      }
      final current = choices
          .where((item) => item['value']?.toString() == value)
          .firstOrNull;
      final label = current?['name']?.toString().trim();
      setState(
        () => _returnedModelLabel = label?.isNotEmpty == true ? label : value,
      );
      break;
    }
    return result;
  }

  @override
  void didUpdateWidget(covariant AcpConfigButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.modelLabel != oldWidget.modelLabel ||
        widget.presentationIdentity != oldWidget.presentationIdentity) {
      _returnedModelLabel = null;
    }
    if (widget.presentationIdentity != oldWidget.presentationIdentity) {
      final popup = _popup;
      // didUpdateWidget runs during build; dismissing the overlay immediately
      // can notify an animation outside the current build subtree.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(popup?.dismiss());
      });
    } else if (_popup != null &&
        (widget.isRunning != oldWidget.isRunning ||
            !mapEquals(widget.pendingValues, oldWidget.pendingValues))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _popupRevision.value++;
      });
    }
  }

  @override
  void dispose() {
    unawaited(_popup?.dismiss());
    _popupRevision.dispose();
    super.dispose();
  }

  Future<void> open(
    BuildContext anchorContext, {
    bool preferBelow = false,
  }) async {
    if (_popup != null || _openingSharedSelector) return;
    final anchor = glassPopupAnchorFromContext(anchorContext);
    if (anchor == null) return;
    final identity = widget.presentationIdentity;
    // The popup is gone before another surface opens, and a conversation
    // switch in between cancels the handoff.
    Future<void> leaveFor(Future<void> Function() action) async {
      if (_openingSharedSelector) return;
      _openingSharedSelector = true;
      try {
        await _popup?.dismiss();
        if (mounted &&
            anchorContext.mounted &&
            identity == widget.presentationIdentity) {
          await action();
        }
      } finally {
        _openingSharedSelector = false;
        if (mounted) widget.onVisibilityChanged?.call(false);
      }
    }

    final handle = showOverlayGlassPopup<void>(
      context: context,
      sourceContext: anchorContext,
      anchor: anchor,
      preferBelow: preferBelow,
      builder: (_) => ValueListenableBuilder<int>(
        valueListenable: _popupRevision,
        builder: (_, _, _) => AcpConfigPanel(
          load: () => _projectConfigResponse(widget.load(), identity),
          refresh: widget.refresh == null
              ? null
              : () => _projectConfigResponse(widget.refresh!(), identity),
          write: (session, option, value) => _projectConfigResponse(
            widget.write(session, option, value),
            identity,
          ),
          readOnly: widget.isRunning,
          pendingValues: widget.pendingValues,
          configureModel: widget.configureModel == null
              ? null
              : () => leaveFor(() => widget.configureModel!(anchorContext)),
          hostSettings: widget.hostSettings,
          leaveFor: leaveFor,
        ),
      ),
    );
    _popup = handle;
    widget.onVisibilityChanged?.call(true);
    try {
      await handle.future;
      await handle.closed;
    } finally {
      if (_popup == handle) _popup = null;
      if (mounted && !_openingSharedSelector) {
        widget.onVisibilityChanged?.call(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final english = Localizations.localeOf(context).languageCode == 'en';
    final rawLabel = (_returnedModelLabel ?? widget.modelLabel ?? '').trim();
    // Provider prefixes are redundant in this narrow control; the complete
    // value remains available to accessibility and in the configuration panel.
    final label = rawLabel.isEmpty
        ? (english ? 'Model' : '模型')
        : rawLabel.split('/').last;
    final palette = context.omniPalette;
    return TextFieldTapRegion(
      child: FlClashPopupSource(
        glass: false,
        color: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        builder: (anchor) => Tooltip(
          message: rawLabel.isEmpty
              ? (english ? 'Model & settings' : '模型与参数')
              : (english ? 'Model & settings: $rawLabel' : '模型与参数：$rawLabel'),
          child: InkWell(
            key: const ValueKey('chat-acp-config-button'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => open(anchor),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 144, minHeight: 36),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      LucideIcons.chevronDown,
                      size: 13,
                      color: palette.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows every declared option, including unfamiliar options, without inventing defaults.
class AcpConfigPanel extends StatefulWidget {
  const AcpConfigPanel({
    super.key,
    required this.load,
    this.refresh,
    required this.write,
    this.readOnly = false,
    this.configureModel,
    this.hostSettings,
    this.leaveFor,
    this.pendingValues = const {},
  });
  final Future<Map<String, dynamic>> Function() load;
  final Future<Map<String, dynamic>> Function()? refresh;
  final AcpConfigWriter write;

  /// A reply is running: only the model and the effort can still change.
  final bool readOnly;
  final Map<String, String> pendingValues;
  final Future<void> Function()? configureModel;
  final AcpHostSettings? hostSettings;

  /// Closes the menu before running an action that opens another surface.
  final Future<void> Function(Future<void> Function() action)? leaveFor;
  @override
  State<AcpConfigPanel> createState() => _AcpConfigPanelState();
}

class _AcpConfigPanelState extends State<AcpConfigPanel> {
  List<Map<String, dynamic>> _options = [];
  String? _sessionId;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _readFailed = false;
  int _loadSerial = 0;

  /// When a change made during the running reply takes effect, by option id.
  final Map<String, String> _appliesNotes = {};
  String? _expandedId;
  bool _showPermissions = false;
  bool _confirmFullAccess = false;
  AgentPermissionMode? _permission;
  int? _mcpCount;
  bool get _english => Localizations.localeOf(context).languageCode == 'en';

  @override
  void initState() {
    super.initState();
    _permission = widget.hostSettings?.permissionMode;
    unawaited(_load());
    unawaited(_loadMcpCount());
  }

  @override
  void didUpdateWidget(covariant AcpConfigPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ended = oldWidget.readOnly && !widget.readOnly;
    if (ended) _appliesNotes.clear();
    if (ended || !mapEquals(widget.pendingValues, oldWidget.pendingValues)) {
      unawaited(_load());
    }
  }

  bool _locked(Map<String, dynamic> option) =>
      widget.readOnly &&
      !const {
        AcpConfigRole.model,
        AcpConfigRole.effort,
      }.contains(acpConfigRole(option));

  Future<void> _loadMcpCount() async {
    final load = widget.hostSettings?.loadEnabledMcpCount;
    if (load == null) return;
    try {
      final count = await load();
      if (mounted) setState(() => _mcpCount = count);
    } catch (error) {
      // The count is a hint; the row still opens the MCP page.
      debugPrint('MCP server count unavailable: $error');
    }
  }

  void _selectPermission(AgentPermissionMode mode) {
    if (mode == AgentPermissionMode.fullAccess &&
        _permission != mode &&
        !_confirmFullAccess) {
      setState(() => _confirmFullAccess = true);
      return;
    }
    final changed = mode != _permission;
    setState(() {
      _permission = mode;
      _confirmFullAccess = false;
      _showPermissions = false;
    });
    if (changed) {
      unawaited(widget.hostSettings!.onPermissionModeChanged!(mode));
    }
  }

  Future<void> _load({bool refresh = false}) async {
    final serial = ++_loadSerial;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // The runtime refuses a refresh while a reply runs.
      final response = await (refresh && !widget.readOnly
          ? (widget.refresh ?? widget.load)
          : widget.load)();
      if (!mounted || serial != _loadSerial) return;
      _readFailed = false;
      _sessionId = (response['sessionId'] ?? response['threadId'])?.toString();
      _options = acpConfigOptions(response);
    } catch (error) {
      if (mounted && serial == _loadSerial) {
        _readFailed = true;
        _error = formatAgentRuntimeErrorForUser(error);
      }
    } finally {
      if (mounted && serial == _loadSerial) setState(() => _loading = false);
    }
  }

  Future<void> _save(Map<String, dynamic> option, Object value) async {
    if (_loading || _saving || _locked(option) || _sessionId == null) return;
    final id = option['id'].toString();
    final duringReply = widget.readOnly;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.write(_sessionId!, id, value);
      if (!mounted) return;
      // The complete official response is authoritative, including dependent
      // options. A choice that still waits has no such response yet.
      if (result['configOptions'] is List) {
        _options = acpConfigOptions(result);
        if (duringReply && widget.readOnly) {
          final meta = result['_meta'];
          final nextStep =
              meta is Map && meta['omnibot/appliesFrom'] == 'next_step';
          _appliesNotes[id] = nextStep
              ? (_english ? 'Applies from the next step' : '下一步生效')
              : (_english ? 'Applies from the next turn' : '下一轮生效');
        }
      }
      _expandedId = null;
    } catch (error) {
      if (mounted) _error = formatAgentRuntimeErrorForUser(error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _valueLabel(Map<String, dynamic> option, Map value) {
    final raw = value['value']?.toString() ?? '';
    if (option['category'] == 'thought_level' ||
        option['id'] == 'reasoning_effort') {
      return raw;
    }
    return value['name']?.toString() ?? raw;
  }

  Widget _option(Map<String, dynamic> option) {
    final id = option['id'].toString();
    final enabled =
        !_loading && !_saving && !_locked(option) && _sessionId != null;
    final label = acpConfigLabel(option, english: _english);
    final value = option['currentValue'];
    final palette = context.omniPalette;
    if (option['type'] == 'boolean') {
      return MergeSemantics(
        child: OmniMenuItem(
          key: ValueKey('acp-config-$id'),
          enabled: enabled,
          onTap: enabled ? () => _save(option, value != true) : null,
          label: label,
          trailing: OmniSettingsSwitch(
            value: value == true,
            enabled: enabled,
            onToggle: (next) => _save(option, next),
          ),
        ),
      );
    }
    final values = <Map>[];
    for (final item
        in (option['options'] as List? ?? const []).whereType<Map>()) {
      if (item['options'] is List) {
        values.addAll((item['options'] as List).whereType<Map>());
      } else {
        values.add(item);
      }
    }
    final pending = widget.pendingValues[id];
    final shown = pending ?? value;
    final current = values.where((item) => item['value'] == shown).firstOrNull;
    final currentLabel = current == null
        ? shown?.toString() ?? '—'
        : _valueLabel(option, current);
    final expandable =
        option['type'] == 'select' &&
        (values.isNotEmpty || option['category'] == 'model');
    final expanded = expandable && _expandedId == id;
    final isThought =
        option['category'] == 'thought_level' || id == 'reasoning_effort';
    return OmniMenuItem(
      key: ValueKey('acp-config-$id'),
      enabled: !_loading && !_saving && expandable,
      onTap: !_loading && !_saving && expandable
          ? () {
              if (option['category'] == 'model' &&
                  widget.configureModel != null) {
                unawaited(widget.configureModel!());
                return;
              }
              setState(() => _expandedId = expanded ? null : id);
              if (!expanded && option['category'] == 'model') {
                unawaited(_load(refresh: true));
              }
            }
          : null,
      child: Row(
        children: [
          Icon(
            isThought
                ? LucideIcons.brain
                : option['category'] == 'model'
                ? LucideIcons.sparkles
                : LucideIcons.slidersHorizontal,
          ),
          const SizedBox(width: OmniMenuStyle.iconGap),
          Expanded(
            child: _labelWithValue(
              label,
              value: currentLabel,
              note: pending != null
                  ? (_english ? 'Applies after this reply' : '本次回复结束后生效')
                  : _appliesNotes[id],
            ),
          ),
          if (expandable) ...[
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, color: palette.textTertiary),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    final host = widget.hostSettings;
    final selected = _options
        .where((item) => item['id'].toString() == _expandedId)
        .firstOrNull;
    if (selected != null) {
      final choices = <Map>[];
      for (final item
          in (selected['options'] as List? ?? const []).whereType<Map>()) {
        if (item['options'] is List) {
          choices.addAll((item['options'] as List).whereType<Map>());
        } else {
          choices.add(item);
        }
      }
      return ConversationModelSelectorContent(
        key: ValueKey('acp-config-choices-$_expandedId'),
        width: 280,
        maxHeight: 420,
        options: (_loading ? <Map>[] : choices)
            .map(
              (item) => ProviderModelOption(
                id: item['value'].toString(),
                displayName: _valueLabel(selected, item),
              ),
            )
            .toList(),
        selectedValue:
            widget.pendingValues[_expandedId] ??
            selected['currentValue']?.toString(),
        modelRowKeyPrefix: 'acp-config-$_expandedId-value',
        showVendorIcons: selected['category'] == 'model',
        showSearchField: selected['category'] == 'model',
        emptyMatchesLabel: _loading
            ? (_english ? 'Loading models…' : '正在实时获取模型…')
            : null,
        onSelectValue: _loading || _saving || _locked(selected)
            ? null
            : (value) => _save(selected, value),
        header: OmniMenuItem(
          key: const ValueKey('acp-config-back'),
          onTap: () => setState(() => _expandedId = null),
          leading: const Icon(Icons.chevron_left_rounded),
          label: acpConfigLabel(selected, english: _english),
        ),
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_saving) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      );
    }
    if (_showPermissions) return _surface(_permissionChoices());
    return _surface([
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 3, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                _english ? 'Model & settings' : '模型与参数',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              widget.readOnly
                  ? (_english ? 'Running' : '运行中')
                  : (_english ? 'Next turn' : '下一轮生效'),
              style: TextStyle(fontSize: 11, color: palette.textTertiary),
            ),
          ],
        ),
      ),
      if (_loading || _saving)
        Padding(
          padding: const EdgeInsets.all(12),
          child: LinearProgressIndicator(
            minHeight: 2,
            color: palette.accentPrimary,
          ),
        ),
      if (host == null && !_loading && _options.isEmpty && _error == null)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            _english
                ? 'This Agent exposes no configurable options'
                : '当前 Agent 未提供可调整参数',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
        ),
      if (host != null) ..._groupedRows(host),
      if (host == null)
        for (var i = 0; i < _options.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Divider(
                height: 1,
                thickness: 0.5,
                color: palette.textTertiary.withValues(alpha: 0.15),
              ),
            ),
          _option(_options[i]),
        ],
      if (host == null &&
          !_loading &&
          _error == null &&
          _options.isNotEmpty &&
          !_options.any(
            (option) =>
                option['category'] == 'thought_level' ||
                option['id'] == 'reasoning_effort',
          ))
        OmniMenuItem(
          key: const ValueKey('acp-reasoning-model-default'),
          onTap: null,
          child: Row(
            children: [
              const Icon(LucideIcons.brain),
              const SizedBox(width: OmniMenuStyle.iconGap),
              Expanded(
                child: _labelWithValue(
                  _english ? 'Reasoning effort' : '思考强度',
                  value: _english ? 'Model default' : '模型默认',
                ),
              ),
            ],
          ),
        ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            _error!,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ),
      if (host == null &&
          (_error != null || _options.isEmpty) &&
          widget.configureModel != null)
        OmniMenuItem(
          onTap: widget.configureModel,
          leading: const Icon(LucideIcons.sparkles),
          label: _english ? 'Choose model' : '选择模型',
        ),
      if (_error != null && _options.isEmpty)
        OmniMenuItem(
          onTap: _load,
          leading: const Icon(LucideIcons.refreshCw),
          label: _english ? 'Reload' : '重新加载',
        ),
    ]);
  }

  Widget _surface(List<Widget> children) => OmniMenuSurface(
    width: 280,
    child: Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              (MediaQuery.sizeOf(context).height -
                      MediaQuery.viewInsetsOf(context).bottom -
                      110)
                  .clamp(150, 420),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );

  Widget _heading(String english, String chinese) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
    child: Text(
      _english ? english : chinese,
      style: TextStyle(fontSize: 11, color: context.omniPalette.textTertiary),
    ),
  );

  /// The value sits below its label: side by side, both wrap or break inside a
  /// word in this narrow menu.
  Widget _labelWithValue(String label, {String? value, String? note}) {
    final palette = context.omniPalette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (value != null)
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: palette.textSecondary),
          ),
        if (note != null)
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: palette.textTertiary),
          ),
      ],
    );
  }

  Widget _hostRow({
    required String id,
    required IconData icon,
    required String label,
    String? value,
    String? note,
    VoidCallback? onTap,
  }) {
    final palette = context.omniPalette;
    return OmniMenuItem(
      key: ValueKey('acp-host-$id'),
      enabled: onTap != null,
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: OmniMenuStyle.iconGap),
          Expanded(
            child: _labelWithValue(label, value: value, note: note),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, color: palette.textTertiary),
          ],
        ],
      ),
    );
  }

  VoidCallback? _leave(Future<void> Function()? action) => action == null
      ? null
      : () => unawaited(widget.leaveFor?.call(action) ?? action());

  List<Widget> _permissionChoices() => [
    OmniMenuItem(
      key: const ValueKey('acp-host-permissions-back'),
      onTap: () => setState(() {
        _showPermissions = false;
        _confirmFullAccess = false;
      }),
      leading: const Icon(Icons.chevron_left_rounded),
      label: _english ? 'Permissions' : '权限',
    ),
    for (final mode in widget.hostSettings!.permissionModes)
      if (!_confirmFullAccess || mode == AgentPermissionMode.fullAccess)
        OmniMenuItem(
          key: ValueKey('acp-host-permission-${mode.name}'),
          onTap: () => _selectPermission(mode),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _confirmFullAccess
                          ? (_english ? 'Allow full access' : '允许完全访问')
                          : acpPermissionLabel(mode, english: _english),
                    ),
                    Text(
                      acpPermissionDescription(mode, english: _english),
                      style: TextStyle(
                        fontSize: 11,
                        color: context.omniPalette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              if (mode == _permission) const Icon(LucideIcons.check),
            ],
          ),
        ),
  ];

  List<Widget> _groupedRows(AcpHostSettings host) {
    List<Widget> declared(AcpConfigRole role) => [
      for (final option in _options)
        if (acpConfigRole(option) == role) _option(option),
    ];
    final settled = !_loading;
    final nextTurn = widget.readOnly
        ? (_english ? 'Applies from the next turn' : '下一轮生效')
        : null;
    final model = declared(AcpConfigRole.model);
    final effort = declared(AcpConfigRole.effort);
    final permission = declared(AcpConfigRole.permission);
    final contextLimit = declared(AcpConfigRole.contextLimit);
    return [
      _heading('Model', '模型'),
      ...model,
      if (settled && model.isEmpty)
        _hostRow(
          id: 'model',
          icon: LucideIcons.sparkles,
          label: _english ? 'Model & provider' : '模型与服务商',
          value: host.modelLabel?.trim().isNotEmpty == true
              ? host.modelLabel!.trim()
              : widget.configureModel == null
              ? (_english ? 'Set by the Agent' : '由 Agent 决定')
              : (_english ? 'Choose' : '选择'),
          onTap: widget.configureModel == null
              ? null
              : () => unawaited(widget.configureModel!()),
        ),
      ...effort,
      // The runtime can deliver an effort only through a declared option. A
      // failed read declares nothing, so it must not claim a default.
      if (settled && effort.isEmpty && !_readFailed)
        _hostRow(
          id: 'effort',
          icon: LucideIcons.brain,
          label: _english ? 'Reasoning effort' : '思考强度',
          value: _english ? 'Model default' : '模型默认',
        ),
      _heading('Session', '会话'),
      ...declared(AcpConfigRole.other),
      ...permission,
      if (settled &&
          permission.isEmpty &&
          _permission != null &&
          host.onPermissionModeChanged != null)
        _hostRow(
          id: 'permissions',
          icon: LucideIcons.shieldCheck,
          label: _english ? 'Permissions' : '权限',
          value: acpPermissionLabel(_permission!, english: _english),
          note: nextTurn,
          onTap: () => setState(() => _showPermissions = true),
        ),
      ...contextLimit,
      if (settled && contextLimit.isEmpty && host.openContextLimit != null)
        _hostRow(
          id: 'context',
          icon: LucideIcons.gauge,
          label: _english ? 'Context limit' : '上下文上限',
          note: nextTurn,
          onTap: _leave(host.openContextLimit),
        ),
      _heading('Setup', '配置'),
      if (host.openMcpServers != null)
        _hostRow(
          id: 'mcp',
          icon: LucideIcons.plug,
          label: _english ? 'MCP servers' : 'MCP 服务',
          value: _mcpCount == null
              ? null
              : (_english ? '$_mcpCount enabled' : '已启用 $_mcpCount 个'),
          onTap: _leave(host.openMcpServers),
        ),
      if (host.openProviders != null)
        _hostRow(
          id: 'providers',
          icon: LucideIcons.server,
          label: _english ? 'Providers' : '模型服务商',
          onTap: _leave(host.openProviders),
        ),
      if (host.openAgentSettings != null)
        _hostRow(
          id: 'agent-settings',
          icon: LucideIcons.settings,
          label: _english ? 'All agent settings' : '全部 Agent 设置',
          onTap: _leave(host.openAgentSettings),
        ),
    ];
  }
}
