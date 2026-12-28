import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/pages/speech_setting/speech_model_picker.dart';
import 'package:ui/features/home/pages/speech_setting/speech_test_buttons.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_action.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/scene_model_config_service.dart';
import 'package:ui/services/voice_playback_coordinator.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/flclash/page_activity.dart';
import 'package:ui/widgets/omni_adaptive_layout.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:ui/widgets/omni_slider.dart';
import 'package:ui/widgets/settings_section_title.dart';
import 'package:ui/widgets/settings_ui.dart';

typedef _SynthesisChoice = ({String mode, String id});

/// Settings for dictation and for reading replies aloud.
class SpeechSettingPage extends StatefulWidget {
  const SpeechSettingPage({super.key});

  static const minSpeed = 0.25;
  static const maxSpeed = 4.0;

  @override
  State<SpeechSettingPage> createState() => _SpeechSettingPageState();
}

class _SpeechSettingPageState extends State<SpeechSettingPage>
    with FlClashPageLoadMixin {
  static const _voiceSuggestions = [
    'alloy',
    'ash',
    'coral',
    'echo',
    'fable',
    'nova',
    'onyx',
    'sage',
    'shimmer',
  ];

  final _voice = TextEditingController();
  final _style = TextEditingController();
  final _tests = SpeechTestController();
  SceneVoiceConfig? _config;
  bool _loadFailed = false;
  bool _saving = false;

  /// Speed while the user drags the slider.
  double? _draggedSpeed;

  /// Lets the dictation switch go back to the provider that it turned off.
  String _lastRecognitionProviderId = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _tests.dispose();
    _voice.dispose();
    _style.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!await waitForPageReady() || !mounted) return;
    if (_loadFailed) setState(() => _loadFailed = false);
    try {
      final config = await SceneModelConfigService.getSceneVoiceConfig();
      if (!await waitForPageReady() || !mounted) return;
      setState(() => _show(config));
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  void _show(SceneVoiceConfig config) {
    final old = _config;
    // Keeps text that the user has not saved yet.
    if (old?.speechSynthesisVoiceId != config.speechSynthesisVoiceId) {
      _voice.text = config.speechSynthesisVoiceId;
    }
    if (old?.speechSynthesisInstructions !=
        config.speechSynthesisInstructions) {
      _style.text = config.speechSynthesisInstructions;
    }
    if (config.speechRecognitionProviderId.isNotEmpty) {
      _lastRecognitionProviderId = config.speechRecognitionProviderId;
    }
    _config = config;
  }

  Future<void> _save(SceneVoiceConfig config) async {
    if (_saving) return;
    _tests.reset();
    setState(() => _saving = true);
    try {
      final saved = await SceneModelConfigService.saveSceneVoiceConfig(config);
      if (mounted) setState(() => _show(saved));
      await VoicePlaybackCoordinator.instance.refreshConfiguration();
      if (mounted) showToast(context.l10n.speechSaved, type: ToastType.success);
    } catch (error) {
      if (mounted) {
        showToast(
          context.l10n.speechSaveFailed('$error'),
          type: ToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _draggedSpeed = null;
        });
      }
    }
  }

  void _setRecognitionProvider(SceneVoiceConfig config, String id) => _save(
    config.copyWith(
      speechRecognitionProviderId: id,
      // A model belongs to its provider. Off keeps it for the next time.
      speechRecognitionModelId: id.isEmpty || id == _lastRecognitionProviderId
          ? null
          : '',
    ),
  );

  void _setSynthesis(SceneVoiceConfig config, _SynthesisChoice choice) {
    final provider = config.speechProviders
        .where((provider) => provider.id == choice.id)
        .firstOrNull;
    final sameProvider =
        provider == null || provider.id == config.speechSynthesisProviderId;
    _save(
      config.copyWith(
        ttsMode: choice.mode,
        speechSynthesisProviderId: provider?.id,
        speechSynthesisModelId: sameProvider ? null : '',
        speechSynthesisVoiceId: sameProvider
            ? null
            : provider.voices.firstOrNull?.id ?? '',
      ),
    );
  }

  Future<void> _pickModel(
    String profileId,
    SpeechModelKind kind,
    String selected,
    SceneVoiceConfig Function(SceneVoiceConfig config, String id) apply,
  ) async {
    final id = await showSpeechModelPicker(
      context,
      profileId: profileId,
      kind: kind,
      selected: selected,
    );
    final config = _config;
    if (id == null || id == selected || config == null || !mounted) return;
    await _save(apply(config, id));
  }

  Future<void> _open(String route) async {
    _tests.reset();
    await context.push(route);
    if (!mounted) return;
    await _load();
    await VoicePlaybackCoordinator.instance.refreshConfiguration();
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: context.omniPalette.pageBackground,
      appBar: CommonAppBar(
        title: context.l10n.speechTitle,
        primary: true,
        frostedBackdrop: true,
      ),
      body: Builder(
        builder: (bodyContext) => OmniContentWidth(
          child: ListView(
            padding: edgeToEdgeScrollPadding(
              bodyContext,
              const EdgeInsets.fromLTRB(22, 12, 22, 32),
              includeTop: true,
            ),
            children: [
              if (config != null) ...[
                ..._buildDictation(config),
                AnimatedBuilder(
                  animation: VoicePlaybackCoordinator.instance,
                  builder: (context, _) => _buildReadAloud(config),
                ),
                if (_missingKey(config)) ...[
                  const SizedBox(height: 14),
                  _buildApiKeyLink(),
                ],
              ] else if (_loadFailed)
                _buildLoadError()
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadError() => OmniGlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.speechLoadFailed,
          style: TextStyle(color: context.omniPalette.textSecondary),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: TerminalAction(
            icon: const Icon(LucideIcons.refreshCw),
            label: Text(context.l10n.speechRetry),
            onPressed: _load,
          ),
        ),
      ],
    ),
  );

  /// The saved provider, or the one that the switch would turn on.
  SpeechProviderOption? _recognizer(SceneVoiceConfig config) {
    if (config.speechRecognitionProviderId.isNotEmpty) {
      return config.recognitionProvider;
    }
    final all = config.speechProviders.where((item) => item.recognition);
    final ready = all.where((item) => item.ready);
    return ready
            .where((item) => item.id == _lastRecognitionProviderId)
            .firstOrNull ??
        ready.firstOrNull ??
        all.firstOrNull;
  }

  bool _missingKey(SceneVoiceConfig config) =>
      _recognizer(config)?.ready == false ||
      (config.usesSpeechProvider && config.synthesisProvider?.ready != true);

  /// Tells why the saved provider does not work, or null when it works.
  String? _problem(String savedId, SpeechProviderOption? provider) {
    if (savedId.isEmpty) return null;
    if (provider == null) return context.l10n.speechProviderDeleted;
    if (provider.ready) return null;
    return context.l10n.speechProviderNotReady(provider.label);
  }

  /// Built-in services bring their voices and have no model list.
  bool _isProfile(SpeechProviderOption provider) => provider.voices.isEmpty;

  bool _canTest(SpeechProviderOption? provider, String model) =>
      provider != null &&
      provider.ready &&
      (!_isProfile(provider) || model.isNotEmpty);

  List<Widget> _buildDictation(SceneVoiceConfig config) {
    final l10n = context.l10n;
    final on = config.speechRecognitionProviderId.isNotEmpty;
    final recognizer = _recognizer(config);
    if (recognizer == null && !on) return const [];
    return [
      SettingsSectionTitle(label: l10n.speechDictation),
      OmniSettingsGroup(
        footer: recognizer == null
            ? null
            : Text(l10n.speechDictationPrivacy(recognizer.label)),
        children: [
          MergeSemantics(
            child: OmniSettingsTile(
              icon: LucideIcons.mic,
              title: l10n.speechDictation,
              subtitle: l10n.speechDictationHint,
              translateText: false,
              trailing: OmniSettingsSwitch(
                key: const Key('speech-dictation-switch'),
                value: on,
                enabled: !_saving && (on || recognizer?.ready == true),
                onToggle: (value) => _setRecognitionProvider(
                  config,
                  value ? recognizer!.id : '',
                ),
              ),
            ),
          ),
          if (on)
            OmniSettingsTile(
              icon: LucideIcons.server,
              title: l10n.speechProvider,
              subtitle: _problem(
                config.speechRecognitionProviderId,
                recognizer,
              ),
              translateText: false,
              trailing: OmniSettingsDropdown<String>(
                dropdownKey: const Key('speech-dictation-provider'),
                value: config.speechRecognitionProviderId,
                selectedLabel: recognizer?.label ?? l10n.speechNotSet,
                options: [
                  for (final provider in config.speechProviders)
                    if (provider.recognition && provider.ready)
                      OmniSettingsOption(
                        value: provider.id,
                        label: provider.label,
                      ),
                ],
                onChanged: _saving
                    ? null
                    : (id) {
                        if (id != null) _setRecognitionProvider(config, id);
                      },
              ),
            ),
          if (on && recognizer != null && _isProfile(recognizer)) ...[
            _buildModelTile(
              key: const Key('speech-dictation-model'),
              model: config.speechRecognitionModelId,
              onTap: () => _pickModel(
                recognizer.id,
                SpeechModelKind.dictation,
                config.speechRecognitionModelId,
                (config, id) => config.copyWith(speechRecognitionModelId: id),
              ),
            ),
            _buildLanguage(config),
          ],
          SpeechTestButton(
            controller: _tests,
            test: SpeechTest.dictation,
            enabled:
                !_saving &&
                on &&
                _canTest(recognizer, config.speechRecognitionModelId),
          ),
        ],
      ),
      const SizedBox(height: 26),
    ];
  }

  Widget _buildModelTile({
    required Key key,
    required String model,
    required VoidCallback onTap,
  }) => OmniSettingsTile(
    key: key,
    icon: LucideIcons.box,
    title: context.l10n.speechModel,
    subtitle: model.isEmpty ? context.l10n.speechNotSet : model,
    translateText: false,
    showChevron: true,
    onTap: _saving ? null : onTap,
  );

  Widget _buildLanguage(SceneVoiceConfig config) {
    final l10n = context.l10n;
    final language = config.speechRecognitionLanguage;
    final languages = {
      '': l10n.speechLanguageAuto,
      'en': 'English',
      'de': 'Deutsch',
      'es': 'Español',
      'fr': 'Français',
      'it': 'Italiano',
      'pt': 'Português',
      'nl': 'Nederlands',
      'pl': 'Polski',
      'tr': 'Türkçe',
      'ru': 'Русский',
      'ar': 'العربية',
      'zh': l10n.speechLanguageChinese,
      'ja': l10n.speechLanguageJapanese,
    };
    return OmniSettingsTile(
      icon: LucideIcons.languages,
      title: l10n.speechLanguage,
      translateText: false,
      trailing: OmniSettingsDropdown<String>(
        dropdownKey: const Key('speech-dictation-language'),
        value: language,
        selectedLabel: languages[language] ?? language,
        options: [
          for (final MapEntry(:key, :value) in languages.entries)
            OmniSettingsOption(value: key, label: value),
        ],
        onChanged: _saving
            ? null
            : (id) {
                if (id != null) {
                  _save(config.copyWith(speechRecognitionLanguage: id));
                }
              },
      ),
    );
  }

  Widget _buildReadAloud(SceneVoiceConfig config) {
    final l10n = context.l10n;
    final bound = VoicePlaybackCoordinator.instance.isVoiceSceneBound;
    final synthesizer = config.usesSpeechProvider
        ? config.synthesisProvider
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionTitle(label: l10n.speechReadAloud),
        OmniSettingsGroup(
          footer: Text(
            synthesizer != null
                ? l10n.speechReadAloudPrivacy(synthesizer.label)
                : bound
                ? l10n.speechPlaybackReady
                : l10n.speechPlaybackUnbound,
          ),
          children: [
            _buildSynthesisChoice(config, synthesizer),
            if (config.ttsMode == SceneVoiceConfig.ttsModeBuiltin)
              OmniSettingsTile(
                key: const Key('speech-scene-link'),
                icon: LucideIcons.fileBox,
                title: l10n.speechSceneLink,
                translateText: false,
                showChevron: true,
                onTap: () => _open('/home/scene_model_setting'),
              ),
            if (synthesizer != null) ...[
              if (_isProfile(synthesizer))
                _buildModelTile(
                  key: const Key('speech-read-model'),
                  model: config.speechSynthesisModelId,
                  onTap: () => _pickModel(
                    synthesizer.id,
                    SpeechModelKind.readAloud,
                    config.speechSynthesisModelId,
                    (config, id) => config.copyWith(speechSynthesisModelId: id),
                  ),
                ),
              _buildVoice(config, synthesizer),
              if (_isProfile(synthesizer)) ...[
                _buildTextField(
                  key: const Key('speech-read-voice-text'),
                  controller: _voice,
                  label: l10n.speechVoiceOther,
                  onSave: (text) =>
                      _save(config.copyWith(speechSynthesisVoiceId: text)),
                ),
                _buildSpeed(config),
                _buildTextField(
                  key: const Key('speech-read-style'),
                  controller: _style,
                  label: l10n.speechStyle,
                  hint: l10n.speechStyleHint,
                  onSave: (text) =>
                      _save(config.copyWith(speechSynthesisInstructions: text)),
                ),
              ],
            ],
            MergeSemantics(
              child: OmniSettingsTile(
                icon: LucideIcons.headphones,
                title: l10n.speechAutoPlay,
                subtitle: bound ? null : l10n.speechAutoPlayUnavailable,
                translateText: false,
                trailing: OmniSettingsSwitch(
                  key: const Key('speech-autoplay-switch'),
                  value: config.autoPlay,
                  enabled: bound && !_saving,
                  onToggle: (value) => _save(config.copyWith(autoPlay: value)),
                ),
              ),
            ),
            SpeechTestButton(
              controller: _tests,
              test: SpeechTest.readAloud,
              enabled:
                  !_saving &&
                  (config.usesSpeechProvider
                      ? _canTest(synthesizer, config.speechSynthesisModelId)
                      : bound),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSynthesisChoice(
    SceneVoiceConfig config,
    SpeechProviderOption? synthesizer,
  ) {
    final l10n = context.l10n;
    final choice = (
      mode: config.ttsMode,
      id: config.usesSpeechProvider ? config.speechSynthesisProviderId : '',
    );
    return OmniSettingsTile(
      icon: LucideIcons.volume2,
      title: l10n.speechProvider,
      subtitle: _problem(choice.id, synthesizer),
      translateText: false,
      trailing: OmniSettingsDropdown<_SynthesisChoice>(
        dropdownKey: const Key('speech-read-provider'),
        value: choice,
        selectedLabel: config.usesSpeechProvider
            ? synthesizer?.label ?? l10n.speechNotSet
            : config.isCustomCurl
            ? l10n.speechCustomCurl
            : l10n.speechSceneModel,
        options: [
          OmniSettingsOption(
            value: (mode: SceneVoiceConfig.ttsModeBuiltin, id: ''),
            label: l10n.speechSceneModel,
          ),
          if (config.hasCustomCurlCommand)
            OmniSettingsOption(
              value: (mode: SceneVoiceConfig.ttsModeCustomCurl, id: ''),
              label: l10n.speechCustomCurl,
            ),
          for (final provider in config.speechProviders)
            if (provider.synthesis)
              OmniSettingsOption(
                value: (
                  mode: SceneVoiceConfig.ttsModeProvider,
                  id: provider.id,
                ),
                label: provider.label,
              ),
        ],
        onChanged: _saving
            ? null
            : (choice) {
                if (choice != null) _setSynthesis(config, choice);
              },
      ),
    );
  }

  Widget _buildVoice(SceneVoiceConfig config, SpeechProviderOption provider) {
    final l10n = context.l10n;
    final chinese = Localizations.localeOf(context).languageCode == 'zh';
    final options = _isProfile(provider)
        ? [
            OmniSettingsOption(value: '', label: l10n.speechLanguageAuto),
            for (final voice in _voiceSuggestions)
              OmniSettingsOption(value: voice, label: voice),
          ]
        : [
            for (final voice in provider.voices)
              OmniSettingsOption(
                value: voice.id,
                label: chinese ? voice.label : voice.englishLabel,
              ),
          ];
    final saved = config.speechSynthesisVoiceId;
    final known = options.any((option) => option.value == saved);
    // A built-in service uses its first voice when the saved one is unknown.
    final value = known || _isProfile(provider) ? saved : options.first.value;
    return OmniSettingsTile(
      icon: LucideIcons.audioWaveform,
      title: l10n.speechVoice,
      translateText: false,
      trailing: OmniSettingsDropdown<String>(
        dropdownKey: const Key('speech-read-voice'),
        value: value,
        selectedLabel: known || !_isProfile(provider) ? null : saved,
        options: options,
        onChanged: _saving
            ? null
            : (id) {
                if (id != null) {
                  _save(config.copyWith(speechSynthesisVoiceId: id));
                }
              },
      ),
    );
  }

  Widget _buildTextField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required ValueChanged<String> onSave,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
    child: TextField(
      key: key,
      controller: controller,
      enabled: !_saving,
      textInputAction: TextInputAction.done,
      onSubmitted: (text) => onSave(text.trim()),
      decoration:
          omniSettingsInputDecoration(
            context,
            hintText: hint ?? label,
            suffixIcon: IconButton(
              tooltip: context.l10n.speechSaveText,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(LucideIcons.check, size: 20),
              onPressed: _saving ? null : () => onSave(controller.text.trim()),
            ),
          ).copyWith(labelText: label),
    ),
  );

  Widget _buildSpeed(SceneVoiceConfig config) {
    final l10n = context.l10n;
    final speed = (_draggedSpeed ?? config.speechSynthesisSpeed ?? 1.0).clamp(
      SpeechSettingPage.minSpeed,
      SpeechSettingPage.maxSpeed,
    );
    String text(double value) => '${value.toStringAsFixed(2)}x';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 6, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.speechSpeed,
                  style: TextStyle(
                    color: context.omniPalette.textPrimary,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                text(speed),
                key: const Key('speech-read-speed-value'),
                style: TextStyle(color: context.omniPalette.textSecondary),
              ),
              IconButton(
                key: const Key('speech-read-speed-reset'),
                tooltip: l10n.speechSpeedReset,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(LucideIcons.rotateCcw, size: 20),
                onPressed: _saving || config.speechSynthesisSpeed == null
                    ? null
                    : () =>
                          _save(config.copyWith(resetSpeechSynthesisSpeed: true)),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              height: 48,
              child: OmniSlider(
                key: const Key('speech-read-speed'),
                value: speed,
                min: SpeechSettingPage.minSpeed,
                max: SpeechSettingPage.maxSpeed,
                divisions: 75,
                semanticLabel: l10n.speechSpeed,
                semanticFormatterCallback: text,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _draggedSpeed = value),
                onChangeEnd: _saving
                    ? null
                    : (value) => _save(
                        config.copyWith(
                          speechSynthesisSpeed:
                              (value * 100).roundToDouble() / 100,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApiKeyLink() => OmniSettingsGroup(
    children: [
      OmniSettingsTile(
        key: const Key('speech-api-key-link'),
        icon: LucideIcons.keyRound,
        iconColor: context.omniPalette.brandPrimary,
        title: context.l10n.speechApiKey,
        subtitle: context.l10n.speechApiKeyDesc,
        translateText: false,
        showChevron: true,
        onTap: () => _open('/home/model_provider_setting'),
      ),
    ],
  );
}
