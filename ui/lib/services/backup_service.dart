import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/state/habitual_hand_controller.dart';
import 'package:ui/l10n/app_locale_controller.dart';
import 'package:ui/services/app_state_service.dart';
import 'package:ui/services/chat_terminal_environment_service.dart';
import 'package:ui/services/home_greeting_settings_service.dart';
import 'package:ui/theme/app_theme_controller.dart';

/// Keys match the native `BackupCategory`.
enum BackupCategory { providers, mcp, models, settings, variables }

class BackupItem {
  BackupItem.fromMap(Map<dynamic, dynamic> map)
    : category = map['category'].toString(),
      name = map['name'].toString(),
      kind = map['kind']?.toString();

  final String category;
  final String name;

  /// Native `BackupWarning.Kind`; null for an overwritten entry.
  final String? kind;

  static List<BackupItem> listFrom(dynamic raw) => [
    for (final item in raw as List? ?? const []) BackupItem.fromMap(item as Map),
  ];
}

class BackupPreview {
  BackupPreview.fromMap(Map<dynamic, dynamic> map)
    : overwrites = BackupItem.listFrom(map['overwrites']),
      warnings = BackupItem.listFrom(map['warnings']),
      mcpChanges = map['mcpChanges'] == true;

  final List<BackupItem> overwrites;
  final List<BackupItem> warnings;
  final bool mcpChanges;
}

/// Failures are [PlatformException]s whose code names the reason.
class BackupService {
  static const int minPasswordLength = 8;
  static const int maxFileBytes = 16 * 1024 * 1024;

  static const _channel = MethodChannel('cn.com.omnimind.bot/Backup');
  static const _fileChannel = MethodChannel('cn.com.omnimind.bot/file_save');

  /// Returns false if the user closed the system dialog.
  static Future<bool> export(
    Set<BackupCategory> categories, {
    String? password,
  }) async {
    final path = await _channel.invokeMethod<String>('export', {
      'categories': [for (final category in categories) category.name],
      'includeSecrets': password != null,
      'password': password,
    });
    final file = File(path!);
    try {
      final date = DateTime.now().toIso8601String().substring(0, 10);
      final saved = await _fileChannel.invokeMethod<String>(
        'saveFileWithSystemDialog',
        {
          'sourcePath': path,
          'fileName': 'omnibot-backup-$date.omnibackup',
          'mimeType': 'application/octet-stream',
        },
      );
      return saved != null;
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  }

  static Future<BackupPreview> preview(Uint8List file, String? password) async {
    final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>('preview', {
      'file': file,
      'password': password,
    });
    return BackupPreview.fromMap(raw!);
  }

  /// The native stores can have changed even when this fails, so the Dart state
  /// is refreshed in both cases.
  static Future<List<BackupItem>> import(
    Uint8List file,
    String? password,
    ProviderContainer container,
  ) async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('import', {
        'file': file,
        'password': password,
      });
      return BackupItem.listFrom(raw);
    } finally {
      await _refresh(container);
    }
  }

  static Future<void> _refresh(ProviderContainer container) async {
    try {
      await (await SharedPreferences.getInstance()).reload();
    } catch (_) {
      // Old cached variables must not be synced over the imported ones.
      return;
    }
    try {
      await ChatTerminalEnvironmentService.syncNativeVariables(
        ChatTerminalEnvironmentService.loadVariables(),
      );
    } on PlatformException {
      // The next app start syncs again; the restart hint covers this.
    }
    // Model providers have no Dart cache: their pages read the native store.
    container.invalidate(appThemeModeProvider);
    container.invalidate(appLanguageModeProvider);
    container.invalidate(habitualHandProvider);
    container.read(appLanguageModeProvider);
    await HomeGreetingSettingsService.reload();
    await AppStateService.applyLanguagePreference();
  }
}
