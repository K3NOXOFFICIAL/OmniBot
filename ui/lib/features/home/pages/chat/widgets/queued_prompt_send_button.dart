import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/theme/theme_context.dart';

/// Sends a queued message early and says how: into the running task, or by
/// stopping that task first.
class QueuedPromptSendButton extends StatelessWidget {
  const QueuedPromptSendButton({
    super.key,
    required this.steers,
    required this.stops,
    required this.onPressed,
  });

  final bool steers;
  final bool stops;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (steers) {
      return Tooltip(
        message: l10n.chatQueueSteerDescription,
        child: TextButton.icon(
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: onPressed,
          icon: const Icon(LucideIcons.cornerDownRight, size: 15),
          label: Text(l10n.chatQueueSteer),
        ),
      );
    }
    final palette = context.omniPalette;
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: stops ? l10n.chatStopAndSend : l10n.chatQueueSendNow,
      icon: Icon(
        LucideIcons.arrowUp,
        size: 16,
        color: onPressed == null ? palette.textTertiary : palette.accentPrimary,
      ),
      onPressed: onPressed,
    );
  }
}
