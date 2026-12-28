import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/attachment_sources.dart';

/// Runs a native copy. The dialog opens when the copy starts, not while the
/// system picker is open.
Future<T> runWithAttachmentCopyDialog<T>(
  BuildContext context,
  Future<T> Function() copy,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final progress = ValueNotifier<AttachmentCopyProgress>((files: 0, bytes: 0));
  DialogRoute<void>? route;
  AttachmentSources.channel.setMethodCallHandler((call) async {
    if (call.method != 'progress') return;
    final data = call.arguments as Map;
    progress.value = (files: data['files'] as int, bytes: data['bytes'] as int);
    if (route != null || !context.mounted) return;
    route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AttachmentCopyDialog(progress: progress),
    );
    unawaited(navigator.push(route!));
  });
  try {
    return await copy();
  } finally {
    AttachmentSources.channel.setMethodCallHandler(null);
    final opened = route;
    if (opened != null && opened.isActive) navigator.removeRoute(opened);
  }
}

/// Null means that the user cancelled.
String? attachmentSourceError(AppLocalizations l10n, Object error) {
  if (error is! PlatformException) return l10n.chatAttachFailed;
  return switch (error.code) {
    'CANCELLED' => null,
    'LIMIT_FILES' => l10n.chatFolderLimitFiles,
    'LIMIT_BYTES' => l10n.chatFolderLimitSize,
    'LIMIT_DEPTH' => l10n.chatFolderLimitDepth,
    'UNREADABLE' => l10n.chatAttachUnreadable(error.message ?? ''),
    'NO_APP' => l10n.chatAttachNoPicker,
    'camera_access_denied' => l10n.chatPhotoPermissionDenied,
    'no_available_camera' => l10n.chatPhotoNoCamera,
    _ => l10n.chatAttachFailed,
  };
}

class _AttachmentCopyDialog extends StatelessWidget {
  const _AttachmentCopyDialog({required this.progress});

  final ValueNotifier<AttachmentCopyProgress> progress;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(AttachmentSources.cancel());
    },
    child: AlertDialog(
      title: Text(context.l10n.chatAttachCopying),
      content: ValueListenableBuilder(
        valueListenable: progress,
        builder: (context, value, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              context.l10n.chatAttachCopyProgress(
                value.files,
                (value.bytes / (1024 * 1024)).toStringAsFixed(1),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('attachment-copy-cancel'),
          onPressed: () => unawaited(AttachmentSources.cancel()),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ],
    ),
  );
}
