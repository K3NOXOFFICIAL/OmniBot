import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_action.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/special_permission.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:ui/widgets/omni_segmented_slider.dart';
import 'package:ui/widgets/settings_ui.dart';

class TerminalServiceForm {
  const TerminalServiceForm({
    required this.name,
    required this.command,
    required this.workingDirectory,
    required this.enabled,
    required this.settings,
    required this.startChanged,
  });

  final String name;
  final String command;
  final String? workingDirectory;
  final bool enabled;

  /// Watchdog fields that were visible. Hidden ones keep their saved value.
  final Map<String, Object> settings;

  /// Whether the command or folder was edited, which needs a restart to apply.
  final bool startChanged;
}

/// Creates a terminal service, or edits [task].
class TerminalServiceDialog extends StatefulWidget {
  const TerminalServiceDialog({super.key, this.task, required this.onSave});

  final EmbeddedTerminalAutoStartTask? task;

  /// Saves the input. The dialog closes only when this returns true, so a
  /// failed save keeps the input.
  final Future<bool> Function(TerminalServiceForm form) onSave;

  @override
  State<TerminalServiceDialog> createState() => _TerminalServiceDialogState();
}

class _TerminalServiceDialogState extends State<TerminalServiceDialog> {
  static const _maxPort = 65535;

  final _formKey = GlobalKey<FormState>();
  late final EmbeddedTerminalAutoStartTask _initial =
      widget.task ?? EmbeddedTerminalAutoStartTask.fromMap(const {});
  late final _name = TextEditingController(text: _initial.name);
  late final _command = TextEditingController(text: _initial.command);
  late final _folder = TextEditingController(
    text: _initial.workingDirectory ?? '/workspace',
  );
  late final _restartDelay = _number(_initial.restartDelaySeconds);
  late final _maxRestarts = _number(_initial.maxRestarts);
  late final _window = _number(_initial.windowMinutes);
  late final _healthInterval = _number(_initial.healthIntervalSeconds);
  late final _healthFailures = _number(_initial.healthFailureThreshold);

  /// One target per type, so trying another type does not lose the input.
  late final _healthTargets = {
    for (final type in EmbeddedTerminalHealthType.values)
      type: TextEditingController(
        text: type == _initial.healthType ? _initial.healthTarget : '',
      ),
  };
  late final String _initialCommand;
  late final String _initialFolder;
  bool _saving = false;
  late bool _enabled = _initial.enabled;
  late bool _watchdog = _initial.watchdog;
  late EmbeddedTerminalHealthType _healthType = _initial.healthType;

  static TextEditingController _number(int value) =>
      TextEditingController(text: '$value');

  @override
  void initState() {
    super.initState();
    _initialCommand = _command.text;
    _initialFolder = _folder.text;
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _command,
      _folder,
      _restartDelay,
      _maxRestarts,
      _window,
      _healthInterval,
      _healthFailures,
      ..._healthTargets.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(
        invalid.first.context,
        alignment: 0.2,
        duration: const Duration(milliseconds: 200),
      );
      return;
    }
    final command = _command.text.trim();
    final folder = _folder.text.trim();
    _saving = true;
    final saved = await widget.onSave(
      TerminalServiceForm(
        name: _name.text.trim(),
        command: command,
        workingDirectory: folder.isEmpty ? null : folder,
        enabled: _enabled,
        settings: {
          'watchdog': _watchdog,
          if (_watchdog) ...{
            'restartDelaySeconds': int.parse(_restartDelay.text),
            'maxRestarts': int.parse(_maxRestarts.text),
            'windowMinutes': int.parse(_window.text),
            'healthType': _healthType.name,
            if (_healthType != EmbeddedTerminalHealthType.none) ...{
              'healthTarget': _healthTargets[_healthType]!.text.trim(),
              'healthIntervalSeconds': int.parse(_healthInterval.text),
              'healthFailureThreshold': int.parse(_healthFailures.text),
            },
          },
        },
        startChanged: command != _initialCommand || folder != _initialFolder,
      ),
    );
    _saving = false;
    // The user can close the dialog while the save runs.
    if (saved && mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  FormFieldValidator<String> _required(String message) =>
      (value) => (value ?? '').trim().isEmpty ? message : null;

  FormFieldValidator<String> _range(int min, int max) {
    final message = context.l10n.serviceRangeError(min, max);
    return (value) {
      final number = int.tryParse(value ?? '');
      return number == null || number < min || number > max ? message : null;
    };
  }

  String? _validateUrl(String? value) {
    final uri = Uri.tryParse((value ?? '').trim());
    final valid =
        uri != null &&
        (uri.isScheme('http') || uri.isScheme('https')) &&
        uri.host.isNotEmpty;
    return valid ? null : context.l10n.serviceUrlError;
  }

  Widget _field({
    Key? key,
    required TextEditingController controller,
    required String label,
    required FormFieldValidator<String>? validator,
    String? hint,
    String? helper,
    bool number = false,
    bool multiline = false,
    TextInputType? keyboardType,
  }) => TextFormField(
    key: key,
    controller: controller,
    validator: validator,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    keyboardType: number ? TextInputType.number : keyboardType,
    inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
    textInputAction: multiline ? null : TextInputAction.next,
    minLines: multiline ? 3 : null,
    maxLines: multiline ? 5 : 1,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
  );

  List<Widget> _buildWatchdogFields() {
    final l10n = context.l10n;
    return [
      const SizedBox(height: 20),
      _field(
        controller: _restartDelay,
        label: l10n.serviceRestartDelay,
        helper: l10n.serviceRestartDelayHelp,
        validator: _range(1, 300),
        number: true,
      ),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _field(
              controller: _maxRestarts,
              label: l10n.serviceMaxRestarts,
              validator: _range(1, 100),
              number: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _field(
              controller: _window,
              label: l10n.serviceWindowMinutes,
              validator: _range(1, 1440),
              number: true,
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      _caption(l10n.serviceMaxRestartsHelp),
      const SizedBox(height: 18),
      Text(
        l10n.serviceHealthCheck,
        style: TextStyle(
          color: context.omniPalette.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OmniSegmentedSlider<EmbeddedTerminalHealthType>(
          keyPrefix: 'service-health',
          value: _healthType,
          options: [
            for (final (type, label) in [
              (EmbeddedTerminalHealthType.none, l10n.serviceHealthNone),
              (EmbeddedTerminalHealthType.tcp, l10n.serviceHealthTcp),
              (EmbeddedTerminalHealthType.http, l10n.serviceHealthHttp),
              (EmbeddedTerminalHealthType.command, l10n.serviceHealthCommand),
            ])
              OmniSegmentedOption(value: type, label: label, id: type.name),
          ],
          onChanged: (type) => setState(() => _healthType = type),
        ),
      ),
      if (_healthType != EmbeddedTerminalHealthType.none)
        ..._buildHealthFields(),
    ];
  }

  List<Widget> _buildHealthFields() {
    final l10n = context.l10n;
    final (label, hint, helper, validator) = switch (_healthType) {
      EmbeddedTerminalHealthType.tcp => (
        l10n.serviceHealthTcp,
        '8080',
        l10n.serviceHealthTcpHelp,
        _range(1, _maxPort),
      ),
      EmbeddedTerminalHealthType.http => (
        l10n.serviceHealthHttp,
        'http://127.0.0.1:8080/health',
        l10n.serviceHealthHttpHelp,
        _validateUrl,
      ),
      _ => (
        l10n.serviceHealthCheckCommand,
        'pgrep node',
        l10n.serviceHealthCommandHelp,
        _required(l10n.serviceHealthCommandError),
      ),
    };
    return [
      const SizedBox(height: 14),
      _field(
        key: ValueKey('service-health-target-${_healthType.name}'),
        controller: _healthTargets[_healthType]!,
        label: label,
        hint: hint,
        helper: helper,
        validator: validator,
        number: _healthType == EmbeddedTerminalHealthType.tcp,
        keyboardType: _healthType == EmbeddedTerminalHealthType.http
            ? TextInputType.url
            : null,
      ),
      const SizedBox(height: 12),
      _field(
        controller: _healthInterval,
        label: l10n.serviceHealthInterval,
        validator: _range(30, 86400),
        number: true,
      ),
      const SizedBox(height: 12),
      _field(
        controller: _healthFailures,
        label: l10n.serviceHealthFailures,
        helper: l10n.serviceHealthFailuresHelp,
        validator: _range(1, 20),
        number: true,
      ),
    ];
  }

  Widget _caption(String text) => Text(
    text,
    style: TextStyle(
      color: context.omniPalette.textSecondary,
      fontSize: 12,
      height: 1.4,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editing = widget.task != null;
    return OmniGlassAlertDialog(
      title: Text(editing ? l10n.alpineEditBootTask : l10n.alpineAddBootTask),
      content: SingleChildScrollView(
        // Room for the first field's floating label.
        padding: const EdgeInsets.only(top: 8),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field(
                controller: _name,
                label: l10n.alpineTaskName,
                hint: l10n.alpineTaskNameExample,
                validator: _required(l10n.alpineTaskNameHint),
              ),
              const SizedBox(height: 12),
              _field(
                controller: _command,
                label: l10n.alpineStartCommand,
                hint: l10n.alpineCommandExample,
                validator: _required(l10n.alpineCommandHint),
                multiline: true,
              ),
              const SizedBox(height: 12),
              _field(
                controller: _folder,
                label: l10n.alpineWorkDir,
                hint: '/workspace',
                validator: null,
              ),
              const SizedBox(height: 14),
              OmniSettingsTile(
                padding: EdgeInsets.zero,
                title: l10n.alpineBootAutoStart,
                translateText: false,
                trailing: OmniSettingsSwitch(
                  value: _enabled,
                  onToggle: (value) => setState(() => _enabled = value),
                ),
              ),
              const SizedBox(height: 14),
              OmniSettingsTile(
                padding: EdgeInsets.zero,
                title: l10n.serviceWatchdog,
                subtitle: l10n.serviceWatchdogDesc,
                translateText: false,
                trailing: OmniSettingsSwitch(
                  value: _watchdog,
                  onToggle: (value) => setState(() => _watchdog = value),
                ),
              ),
              if (_watchdog) ..._buildWatchdogFields(),
            ],
          ),
        ),
      ),
      actions: [
        TerminalAction(
          inline: true,
          onPressed: () => Navigator.of(context).pop(),
          label: Text(context.trLegacy('取消')),
        ),
        TerminalAction(
          primary: true,
          onPressed: _submit,
          label: Text(
            editing ? context.trLegacy('保存') : context.trLegacy('创建'),
          ),
        ),
      ],
    );
  }
}
