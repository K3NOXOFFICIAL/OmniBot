import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/pages/settings/advanced_diagnostics_block.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/runtime_tunables_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/omni_adaptive_layout.dart';
import 'package:ui/widgets/omni_slider.dart';
import 'package:ui/widgets/settings_detail_sheet.dart';
import 'package:ui/widgets/settings_ui.dart';

String _label(RuntimeTunable tunable, int value) =>
    tunable.unit.isEmpty ? '$value' : '$value ${tunable.unit}';

/// Renders the native tunable registry. A new tunable needs no code here.
class AdvancedSettingPage extends StatefulWidget {
  const AdvancedSettingPage({super.key});

  @override
  State<AdvancedSettingPage> createState() => _AdvancedSettingPageState();
}

class _AdvancedSettingPageState extends State<AdvancedSettingPage> {
  final _search = TextEditingController();
  List<RuntimeTunable>? _tunables;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final tunables = await RuntimeTunablesService.load();
      if (!mounted) return;
      setState(() {
        _tunables = tunables;
        _loadFailed = false;
      });
    } catch (error) {
      debugPrint('Runtime tunables not available: $error');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// Returns false when the native side did not store the value.
  Future<bool> _set(RuntimeTunable tunable, Object value) async {
    try {
      final saved = await RuntimeTunablesService.set(tunable.key, value);
      if (!mounted) return true;
      setState(() {
        _tunables = [
          for (final row in _tunables!) row.key == saved.key ? saved : row,
        ];
      });
      if (value is int && saved.value != value) {
        showToast(
          context.l10n.advancedAdjusted(
            _label(saved, saved.value),
            '${saved.min}',
            '${saved.max}',
          ),
        );
      }
      return true;
    } on PlatformException catch (error) {
      _showSaveError(error);
      return false;
    }
  }

  Future<void> _reset([String? key]) async {
    try {
      final tunables = await RuntimeTunablesService.reset(key);
      if (mounted) setState(() => _tunables = tunables);
    } on PlatformException catch (error) {
      _showSaveError(error);
    }
  }

  void _showSaveError(PlatformException error) {
    debugPrint('Runtime tunable not saved: $error');
    if (mounted) {
      showToast(context.l10n.settingsSaveFailed, type: ToastType.error);
    }
  }

  Future<void> _confirmResetAll() async {
    final l10n = context.l10n;
    final confirmed = await showCustomConfirmDialog(
      context,
      title: l10n.advancedResetAll,
      content: l10n.advancedResetAllConfirm,
      cancelText: l10n.dialogCancel,
      confirmText: l10n.advancedReset,
    );
    if (confirmed == true) await _reset();
  }

  void _edit(RuntimeTunable tunable) => showSettingsDetailSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _TunableEditor(
      tunable: tunable,
      onSave: (value) => _set(tunable, value),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    backgroundColor: context.omniPalette.pageBackground,
    appBar: CommonAppBar(
      title: context.l10n.advancedTitle,
      primary: true,
      frostedBackdrop: true,
    ),
    body: Builder(
      builder: (bodyContext) => OmniContentWidth(
        child: SafeArea(
          top: false,
          bottom: false,
          child: ListView(
            padding: edgeToEdgeScrollPadding(
              bodyContext,
              const EdgeInsets.fromLTRB(22, 12, 22, 32),
              includeTop: true,
            ),
            children: _buildContent(),
          ),
        ),
      ),
    ),
  );

  List<Widget> _buildContent() {
    final l10n = context.l10n;
    final tunables = _tunables;
    if (tunables == null) {
      return [
        if (_loadFailed)
          OmniSettingsGroup(
            children: [
              OmniSettingsTile(
                icon: LucideIcons.refreshCw,
                title: l10n.advancedLoadFailed,
                onTap: _load,
                translateText: false,
              ),
            ],
          ),
      ];
    }
    final groups = <String, List<RuntimeTunable>>{};
    for (final tunable in tunables) {
      if (tunable.matches(_search.text)) {
        groups.putIfAbsent(tunable.group, () => []).add(tunable);
      }
    }
    final language = Localizations.localeOf(context).languageCode;
    const gap = SizedBox(height: 22);
    return [
      OmniSettingsCard(
        child: Text(
          l10n.advancedWarning,
          style: TextStyle(
            fontSize: 13,
            height: 1.45,
            color: context.omniPalette.textSecondary,
          ),
        ),
      ),
      const SizedBox(height: 14),
      OmniSettingsSearchField(
        controller: _search,
        hintText: l10n.advancedSearchHint,
        onChanged: (_) => setState(() {}),
      ),
      gap,
      if (groups.isEmpty) Center(child: Text(l10n.advancedNoMatch)),
      for (final rows in groups.values) ...[
        OmniSettingsGroup(
          title: rows.first.groupTitle(language),
          translateTitle: false,
          dividerIndent: 18,
          children: [for (final row in rows) _buildRow(row, language)],
        ),
        gap,
      ],
      if (tunables.any((tunable) => tunable.changed))
        OmniSettingsGroup(
          children: [
            OmniSettingsTile(
              icon: LucideIcons.rotateCcw,
              title: l10n.advancedResetAll,
              onTap: _confirmResetAll,
              isDestructive: true,
              translateText: false,
            ),
          ],
        ),
      gap,
      AdvancedDiagnosticsBlock(tunables: tunables),
    ];
  }

  Widget _buildRow(RuntimeTunable tunable, String language) {
    final l10n = context.l10n;
    final isInt = tunable.type == 'int';
    final isBool = tunable.type == 'bool';
    final notes = [
      l10n.advancedDefault(
        isBool
            ? (tunable.defaultValue == 1 ? l10n.advancedOn : l10n.advancedOff)
            : _label(tunable, tunable.defaultValue),
      ),
      if (isInt) l10n.advancedRange('${tunable.min}', '${tunable.max}'),
      switch (tunable.applies) {
        'next_turn' => l10n.advancedAppliesNextTurn,
        'agent_restart' => l10n.advancedAppliesAgentRestart,
        _ => l10n.advancedAppliesLive,
      },
    ];
    return OmniSettingsTile(
      key: ValueKey('tunable-${tunable.key}'),
      title: tunable.title(language),
      subtitle: tunable.description(language),
      bottomNote: notes.join(' · '),
      translateText: false,
      onTap: isInt
          ? () => _edit(tunable)
          : isBool
          ? () => _set(tunable, tunable.value == 0)
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tunable.changed)
            IconButton(
              key: ValueKey('tunable-reset-${tunable.key}'),
              tooltip: l10n.advancedReset,
              icon: const Icon(LucideIcons.rotateCcw, size: 18),
              onPressed: () => _reset(tunable.key),
            ),
          if (isBool)
            OmniSettingsSwitch(
              value: tunable.value == 1,
              onToggle: (next) => _set(tunable, next),
            )
          else if (isInt)
            Text(
              _label(tunable, tunable.value),
              style: TextStyle(
                fontSize: 14,
                color: tunable.changed
                    ? context.omniPalette.accentPrimary
                    : context.omniPalette.textSecondary,
              ),
            )
          else
            OmniSettingsDropdown<int>(
              value: tunable.value,
              options: [
                for (final choice in tunable.choices)
                  OmniSettingsOption(
                    value: choice,
                    label: _label(tunable, choice),
                  ),
              ],
              onChanged: (next) {
                if (next != null) _set(tunable, next);
              },
            ),
        ],
      ),
    );
  }
}

/// Slider plus exact entry. An entry outside the range is sent as typed: the
/// native registry clamps it and the page reports the stored value.
class _TunableEditor extends StatefulWidget {
  const _TunableEditor({required this.tunable, required this.onSave});

  final RuntimeTunable tunable;
  final Future<bool> Function(int value) onSave;

  @override
  State<_TunableEditor> createState() => _TunableEditorState();
}

class _TunableEditorState extends State<_TunableEditor> {
  late final _entry = TextEditingController(text: '${widget.tunable.value}');
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  Future<void> _save(int value) async {
    setState(() => _saving = true);
    final saved = await widget.onSave(value);
    if (!mounted) return;
    if (saved) return Navigator.of(context).pop();
    setState(() {
      _saving = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tunable = widget.tunable;
    final l10n = context.l10n;
    final language = Localizations.localeOf(context).languageCode;
    final value = int.tryParse(_entry.text);
    final sliderValue = (value ?? tunable.value)
        .clamp(tunable.min, tunable.max)
        .toDouble();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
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
            Text(
              tunable.title(language),
              style: TextStyle(
                fontSize: 17,
                color: context.omniPalette.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            OmniSlider(
              min: tunable.min.toDouble(),
              max: tunable.max.toDouble(),
              value: sliderValue,
              label: _label(tunable, sliderValue.round()),
              semanticLabel: tunable.title(language),
              onChanged: (next) =>
                  setState(() => _entry.text = '${next.round()}'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _entry,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(9),
              ],
              onChanged: (_) => setState(() => _failed = false),
              decoration: omniSettingsInputDecoration(
                context,
                labelText: tunable.unit.isEmpty ? null : tunable.unit,
                helperText: l10n.advancedRange(
                  '${tunable.min}',
                  '${tunable.max}',
                ),
                errorText: _failed ? l10n.settingsSaveFailed : null,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: value == null || _saving ? null : () => _save(value),
              child: Text(l10n.advancedSave),
            ),
          ],
        ),
      ),
    );
  }
}
