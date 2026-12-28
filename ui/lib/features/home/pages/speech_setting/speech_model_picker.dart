import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_action.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:ui/widgets/settings_ui.dart';

enum SpeechModelKind { dictation, readAloud }

/// Lets the user pick or type a model of the provider profile [profileId].
/// Returns the model id, or null when the user closes the sheet.
Future<String?> showSpeechModelPicker(
  BuildContext context, {
  required String profileId,
  required SpeechModelKind kind,
  String? selected,
}) => showOmniGlassCardSheet<String>(
  context: context,
  builder: (_) => _SpeechModelPicker(
    profileId: profileId,
    kind: kind,
    selected: selected?.trim() ?? '',
  ),
);

final _dictationName = RegExp(
  r'whisper|transcri|speech-to-text|parakeet|scribe|(?<![a-z])(stt|asr)(?![a-z])',
);
final _readAloudName = RegExp(
  r'speech|voice|kokoro|orpheus|(?<![a-z])tts(?![a-z])',
);

@visibleForTesting
bool isLikelySpeechModel(ProviderModelOption model, SpeechModelKind kind) {
  final name = '${model.id} ${model.displayName}'.toLowerCase();
  final dictation = _dictationName.hasMatch(name);
  return switch (kind) {
    // Chat models that also hear audio do not offer transcription.
    SpeechModelKind.dictation =>
      dictation ||
          (model.inputModalities.contains('audio') &&
              !model.inputModalities.contains('text')),
    SpeechModelKind.readAloud =>
      !dictation &&
          (_readAloudName.hasMatch(name) ||
              model.outputModalities.contains('audio')),
  };
}

typedef _Entry = ({String id, String name, String searchText, bool likely});

class _SpeechModelPicker extends StatefulWidget {
  const _SpeechModelPicker({
    required this.profileId,
    required this.kind,
    required this.selected,
  });

  final String profileId;
  final SpeechModelKind kind;
  final String selected;

  @override
  State<_SpeechModelPicker> createState() => _SpeechModelPickerState();
}

class _SpeechModelPickerState extends State<_SpeechModelPicker> {
  static const _searchDelay = Duration(milliseconds: 200);

  final _search = TextEditingController();
  Timer? _searchTimer;
  bool _loading = true;
  Object? _error;

  /// Likely speech models first. Sorted once per load, not per build.
  List<_Entry> _entries = const [];
  List<_Entry> _matches = const [];

  @override
  void initState() {
    super.initState();
    unawaited(
      _load(
        () => ModelProviderConfigService.getStoredModelOptionsForProfile(
          widget.profileId,
          enrichMetadata: false,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load(Future<List<ProviderModelOption>> Function() read) async {
    try {
      final models = await read();
      if (!mounted) return;
      final entries = [
        for (final model in models)
          (
            id: model.id,
            name: model.displayName,
            searchText: '${model.id} ${model.displayName}'.toLowerCase(),
            likely: isLikelySpeechModel(model, widget.kind),
          ),
      ];
      setState(() {
        _entries = [
          ...entries.where((entry) => entry.likely),
          ...entries.where((entry) => !entry.likely),
        ];
        _applySearch();
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fetch() {
    setState(() {
      _loading = true;
      _error = null;
    });
    unawaited(
      _load(
        () => ModelProviderConfigService.fetchModels(
          profileId: widget.profileId,
          forceRefresh: true,
        ),
      ),
    );
  }

  void _applySearch() {
    final query = _search.text.trim().toLowerCase();
    _matches = query.isEmpty
        ? _entries
        : [
            for (final entry in _entries)
              if (entry.searchText.contains(query)) entry,
          ];
  }

  void _searchChanged(String _) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDelay, () => setState(_applySearch));
  }

  void _pick(String id) => Navigator.of(context).pop(id);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return OmniGlassCardBody(
      padding: const EdgeInsets.all(18),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.speechModel, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          OmniSettingsSearchField(
            controller: _search,
            hintText: l10n.speechModelSearch,
            height: 48,
            onChanged: _searchChanged,
          ),
          ValueListenableBuilder(
            valueListenable: _search,
            builder: (context, value, _) {
              final id = value.text.trim();
              if (id.isEmpty) return const SizedBox.shrink();
              return OmniSettingsTile(
                key: const Key('speech-model-manual'),
                icon: LucideIcons.plus,
                title: l10n.speechModelUseId(id),
                translateText: false,
                showChevron: false,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                onTap: () => _pick(id),
              );
            },
          ),
          const SizedBox(height: 8),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    final l10n = context.l10n;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_entries.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _message(switch (_error) {
                null => l10n.speechModelNone,
                PlatformException(:final message?) => message,
                final error => '$error',
              }),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: TerminalAction(
                  icon: const Icon(LucideIcons.refreshCw),
                  label: Text(l10n.speechModelFetch),
                  onPressed: _fetch,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_matches.isEmpty) return Center(child: _message(l10n.speechModelNoMatch));
    return ListView.builder(
      itemCount: _matches.length,
      itemExtent: 24 + MediaQuery.textScalerOf(context).scale(40),
      itemBuilder: (context, index) => _buildRow(_matches[index]),
    );
  }

  Widget _message(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(color: context.omniPalette.textSecondary),
  );

  Widget _buildRow(_Entry entry) {
    final palette = context.omniPalette;
    final selected = entry.id == widget.selected;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: ValueKey('speech-model-${entry.id}'),
        onTap: () => _pick(entry.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: palette.textPrimary, fontSize: 15),
                    ),
                    if (entry.name != entry.id)
                      Text(
                        entry.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (entry.likely)
                Icon(
                  LucideIcons.audioLines,
                  size: 18,
                  color: palette.textTertiary,
                  semanticLabel: context.l10n.speechModelLikely,
                ),
              if (selected) ...[
                const SizedBox(width: 10),
                Icon(LucideIcons.check, size: 18, color: palette.brandPrimary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
