import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/chat_message_model.dart';
import 'package:ui/widgets/glass_popup.dart';
import 'package:ui/widgets/omni_menu.dart';

enum ChatReplyAction {
  copy,
  regenerate,
  shorter,
  easier,
  detailed,
  bullets,
  steps,
  friendly,
  formal,
  branch,
  delete,
}

/// What the user can do with one finished reply at this moment.
typedef ChatReplyCapabilities = ({
  bool copy,
  bool regenerate,
  bool restyle,
  bool branch,
  bool delete,
});

typedef OnChatReplyAction = void Function(
  ChatMessageModel message,
  ChatReplyAction action,
);

/// The regenerate button of the latest reply and the menu of every reply.
class ChatReplyActionsBar extends StatefulWidget {
  const ChatReplyActionsBar({
    super.key,
    required this.messageId,
    required this.capabilities,
    required this.color,
    required this.onSelected,
  });

  final String messageId;
  final ChatReplyCapabilities capabilities;
  final Color color;
  final ValueChanged<ChatReplyAction> onSelected;

  @override
  State<ChatReplyActionsBar> createState() => _ChatReplyActionsBarState();
}

class _ChatReplyActionsBarState extends State<ChatReplyActionsBar> {
  static const _styles = [
    ChatReplyAction.detailed,
    ChatReplyAction.bullets,
    ChatReplyAction.steps,
    ChatReplyAction.friendly,
    ChatReplyAction.formal,
  ];

  Future<void> _openMenu(BuildContext anchorContext) async {
    final anchor = glassPopupAnchorFromContext(anchorContext);
    if (anchor == null) return;
    final can = widget.capabilities;
    // null opens the styles; a dismissed menu returns no record at all.
    final choice = await _showMenu(anchor, [
      if (can.copy) ChatReplyAction.copy,
      if (can.regenerate) ChatReplyAction.regenerate,
      if (can.restyle) ...[
        ChatReplyAction.shorter,
        ChatReplyAction.easier,
        null,
      ],
      if (can.branch) ChatReplyAction.branch,
      if (can.delete) ChatReplyAction.delete,
    ]);
    if (choice == null) return;
    var action = choice.$1;
    if (action == null) {
      if (!mounted) return;
      action = (await _showMenu(anchor, _styles))?.$1;
    }
    if (action != null) widget.onSelected(action);
  }

  Future<(ChatReplyAction?,)?> _showMenu(
    Rect anchor,
    List<ChatReplyAction?> actions,
  ) {
    return showGlassPopup<(ChatReplyAction?,)>(
      context: context,
      anchor: anchor,
      overlapAnchor: false,
      child: OmniMenuSurface(
        width: 232,
        child: Builder(
          builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final action in actions)
                OmniMenuItem(
                  key: ValueKey('reply-action-${action?.name ?? 'style'}'),
                  onTap: () => Navigator.of(context).pop((action,)),
                  label: _label(context, action),
                  leading: Icon(_icon(action)),
                  trailing: action == null
                      ? const Icon(LucideIcons.chevronRight)
                      : null,
                  destructive: action == ChatReplyAction.delete,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _label(BuildContext context, ChatReplyAction? action) {
    final l10n = context.l10n;
    return switch (action) {
      null => l10n.chatReplyChangeStyle,
      ChatReplyAction.copy => l10n.chatReplyCopy,
      ChatReplyAction.regenerate => l10n.chatReplyRegenerate,
      ChatReplyAction.shorter => l10n.chatReplyShorter,
      ChatReplyAction.easier => l10n.chatReplyEasier,
      ChatReplyAction.detailed => l10n.chatReplyDetailed,
      ChatReplyAction.bullets => l10n.chatReplyBullets,
      ChatReplyAction.steps => l10n.chatReplySteps,
      ChatReplyAction.friendly => l10n.chatReplyFriendly,
      ChatReplyAction.formal => l10n.chatReplyFormal,
      ChatReplyAction.branch => l10n.chatReplyBranch,
      ChatReplyAction.delete => l10n.chatMessageDelete,
    };
  }

  IconData _icon(ChatReplyAction? action) => switch (action) {
    null => LucideIcons.palette,
    ChatReplyAction.copy => LucideIcons.copy,
    ChatReplyAction.regenerate => LucideIcons.rotateCw,
    ChatReplyAction.shorter => LucideIcons.minimize2,
    ChatReplyAction.easier => LucideIcons.lightbulb,
    ChatReplyAction.detailed => LucideIcons.maximize2,
    ChatReplyAction.bullets => LucideIcons.list,
    ChatReplyAction.steps => LucideIcons.listOrdered,
    ChatReplyAction.friendly => LucideIcons.smile,
    ChatReplyAction.formal => LucideIcons.briefcase,
    ChatReplyAction.branch => LucideIcons.gitBranch,
    ChatReplyAction.delete => LucideIcons.trash2,
  };

  Widget _button({
    required String name,
    required String tooltip,
    required IconData icon,
    required ValueChanged<BuildContext> onPressed,
  }) {
    return Builder(
      builder: (buttonContext) => IconButton(
        key: ValueKey('reply-$name-${widget.messageId}'),
        tooltip: tooltip,
        onPressed: () => onPressed(buttonContext),
        style: IconButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(32, 28),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(icon, size: 14, color: widget.color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (widget.capabilities.regenerate)
        _button(
          name: 'regenerate',
          tooltip: context.l10n.chatReplyRegenerate,
          icon: LucideIcons.rotateCw,
          onPressed: (_) => widget.onSelected(ChatReplyAction.regenerate),
        ),
      _button(
        name: 'more',
        tooltip: context.l10n.chatReplyMore,
        icon: LucideIcons.ellipsis,
        onPressed: _openMenu,
      ),
    ],
  );
}
