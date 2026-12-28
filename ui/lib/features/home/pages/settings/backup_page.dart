import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/backup_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/omni_adaptive_layout.dart';
import 'package:ui/widgets/settings_ui.dart';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final Set<BackupCategory> _selected = BackupCategory.values.toSet();
  final _passwordController = TextEditingController();
  final _repeatController = TextEditingController();
  bool _includeSecrets = false;
  bool _busy = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _repeatController.dispose();
    super.dispose();
  }

  String _categoryLabel(String key) => switch (key) {
    'providers' => context.l10n.backupCategoryProviders,
    'mcp' => context.l10n.backupCategoryMcp,
    'models' => context.l10n.backupCategoryModels,
    'settings' => context.l10n.backupCategorySettings,
    _ => context.l10n.backupCategoryVariables,
  };

  String _errorText(Object error) {
    final l10n = context.l10n;
    return switch (error is PlatformException ? error.code : '') {
      'NOT_A_BACKUP' => l10n.backupErrorNotABackup,
      'UNSUPPORTED_VERSION' => l10n.backupErrorVersion,
      'CORRUPT' => l10n.backupErrorCorrupt,
      'PASSWORD_REQUIRED' || 'PASSWORD_TOO_SHORT' => l10n.backupPasswordTooShort,
      'WRONG_PASSWORD_OR_TAMPERED' => l10n.backupErrorWrongPassword,
      'WRITE_FAILED' => l10n.backupErrorWrite,
      'RESTORE_FAILED' => l10n.backupErrorRestore,
      _ => l10n.backupErrorGeneric,
    };
  }

  String _warningText(BackupItem item) {
    final l10n = context.l10n;
    final reason = switch (item.kind) {
      'ACCOUNT_PROVIDER_SKIPPED' => l10n.backupWarningAccount,
      'PROVIDER_MISSING' => l10n.backupWarningProviderMissing,
      'CREDENTIAL_REQUIRED' => l10n.backupWarningCredential,
      'VARIABLE_VALUE_REQUIRED' => l10n.backupWarningVariable,
      'FELL_BACK_TO_BUILTIN' => l10n.backupWarningBuiltin,
      _ => l10n.backupWarningInvalid,
    };
    return '${_itemText(item)}: $reason';
  }

  String _itemText(BackupItem item) =>
      '${_categoryLabel(item.category)} · ${item.name}';

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showToast(_errorText(error), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
    final password = _includeSecrets ? _passwordController.text : null;
    if (password != null) {
      if (password.length < BackupService.minPasswordLength) {
        showToast(context.l10n.backupPasswordTooShort, type: ToastType.error);
        return;
      }
      if (password != _repeatController.text) {
        showToast(context.l10n.backupPasswordMismatch, type: ToastType.error);
        return;
      }
    }
    final saved = await BackupService.export(_selected, password: password);
    if (!saved || !mounted) return;
    _passwordController.clear();
    _repeatController.clear();
    showToast(context.l10n.backupExported, type: ToastType.success);
  });

  Future<void> _import() => _run(() async {
    final picked = await FilePicker.pickFile(type: FileType.any);
    if (picked == null) return;
    final length = await picked.length();
    if (!mounted) return;
    if (length != null && length > BackupService.maxFileBytes) {
      showToast(context.l10n.backupErrorNotABackup, type: ToastType.error);
      return;
    }
    final file = await picked.readAsBytes();

    String? password;
    BackupPreview? preview;
    while (preview == null) {
      try {
        preview = await BackupService.preview(file, password);
      } on PlatformException catch (error) {
        const retry = {
          'PASSWORD_REQUIRED',
          'PASSWORD_TOO_SHORT',
          'WRONG_PASSWORD_OR_TAMPERED',
        };
        if (!retry.contains(error.code)) rethrow;
        if (!mounted) return;
        password = await _askPassword(
          password == null ? null : _errorText(error),
        );
        if (password == null) return;
      }
    }
    if (!mounted || !await _confirm(preview) || !mounted) return;

    // The refresh must also run if this page is closed during the import.
    final container = ProviderScope.containerOf(context, listen: false);
    String title;
    var lines = <String>[];
    try {
      final warnings = await BackupService.import(file, password, container);
      if (!mounted) return;
      title = context.l10n.backupImported;
      lines = warnings.map(_warningText).toList();
    } catch (error) {
      if (!mounted) return;
      title = context.l10n.backupImportFailed;
      lines = [_errorText(error)];
    }
    await AppDialog.alert(
      context,
      title: title,
      content: _buildLines([...lines, context.l10n.backupRestartHint]),
      confirmText: context.l10n.backupOk,
    );
  });

  Future<String?> _askPassword(String? error) async {
    var value = '';
    final confirmed = await AppDialog.confirm(
      context,
      title: context.l10n.backupPasswordTitle,
      content: _passwordField(
        const Key('backup-import-password'),
        context.l10n.backupPassword,
        onChanged: (text) => value = text,
        errorText: error,
      ),
      cancelText: context.l10n.backupCancel,
      confirmText: context.l10n.backupContinue,
    );
    return confirmed == true ? value : null;
  }

  Future<bool> _confirm(BackupPreview preview) async {
    final l10n = context.l10n;
    final confirmed = await AppDialog.confirm(
      context,
      title: l10n.backupPreviewTitle,
      content: _buildLines([
        if (preview.overwrites.isEmpty)
          l10n.backupNoOverwrites
        else ...[
          l10n.backupOverwrites,
          for (final item in preview.overwrites) '• ${_itemText(item)}',
        ],
        if (preview.warnings.isNotEmpty) ...[
          l10n.backupWarnings,
          for (final item in preview.warnings) '• ${_warningText(item)}',
        ],
        if (preview.mcpChanges) l10n.backupMcpWarning,
      ]),
      cancelText: l10n.backupCancel,
      confirmText: l10n.backupImportAction,
    );
    return confirmed == true;
  }

  Widget _buildLines(List<String> lines) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            line,
            style: TextStyle(
              color: context.omniPalette.textSecondary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
    ],
  );

  Widget _passwordField(
    Key key,
    String label, {
    TextEditingController? controller,
    ValueChanged<String>? onChanged,
    String? errorText,
  }) => TextField(
    key: key,
    controller: controller,
    onChanged: onChanged,
    obscureText: true,
    autocorrect: false,
    enableSuggestions: false,
    style: context.omniInputTextStyle,
    decoration: omniSettingsInputDecoration(
      context,
      labelText: label,
      errorText: errorText,
    ),
  );

  Widget _checkTile(String id, String title, bool value, VoidCallback toggle) {
    final onTap = _busy ? null : () => setState(toggle);
    return OmniSettingsTile(
      title: title,
      translateText: false,
      showChevron: false,
      onTap: onTap,
      trailing: Checkbox(
        key: Key('backup-check-$id'),
        value: value,
        activeColor: context.omniPalette.accentPrimary,
        onChanged: onTap == null ? null : (_) => onTap(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    );
  }

  Widget _button(Key key, String label, VoidCallback? onPressed) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      key: key,
      onPressed: _busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: context.omniPalette.accentPrimary,
        foregroundColor: context.onAccent,
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = _selected.length == BackupCategory.values.length;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: context.omniPalette.pageBackground,
      appBar: CommonAppBar(
        title: l10n.backupTitle,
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
              children: [
                OmniSettingsGroup(
                  title: l10n.backupExportSection,
                  translateTitle: false,
                  dividerIndent: 18,
                  footer: Text(l10n.backupSecretsHint),
                  children: [
                    _checkTile('all', l10n.backupEverything, all, () {
                      _selected.clear();
                      if (!all) _selected.addAll(BackupCategory.values);
                    }),
                    for (final category in BackupCategory.values)
                      _checkTile(
                        category.name,
                        _categoryLabel(category.name),
                        _selected.contains(category),
                        () => _selected.remove(category) ||
                            _selected.add(category),
                      ),
                    OmniSettingsTile(
                      icon: LucideIcons.keyRound,
                      title: l10n.backupIncludeSecrets,
                      translateText: false,
                      trailing: OmniSettingsSwitch(
                        key: const Key('backup-include-secrets'),
                        value: _includeSecrets,
                        enabled: !_busy,
                        onToggle: (value) =>
                            setState(() => _includeSecrets = value),
                      ),
                    ),
                    if (_includeSecrets)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _passwordField(
                              const Key('backup-password'),
                              l10n.backupPassword,
                              controller: _passwordController,
                            ),
                            const SizedBox(height: 12),
                            _passwordField(
                              const Key('backup-password-repeat'),
                              l10n.backupPasswordRepeat,
                              controller: _repeatController,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _button(
                  const Key('backup-export'),
                  l10n.backupExportAction,
                  _selected.isEmpty ? null : _export,
                ),
                const SizedBox(height: 28),
                OmniSettingsGroup(
                  title: l10n.backupImportSection,
                  translateTitle: false,
                  footer: Text(l10n.backupImportHint),
                  children: [
                    OmniSettingsTile(
                      tileKey: const Key('backup-import'),
                      icon: LucideIcons.fileInput,
                      title: l10n.backupChooseFile,
                      translateText: false,
                      onTap: _busy ? null : _import,
                    ),
                  ],
                ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
