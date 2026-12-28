part of 'chat_input_area.dart';

/// What send does with a draft while a reply is running.
class ChatBusySendControl {
  const ChatBusySendControl({
    required this.selected,
    required this.onSend,
    required this.onSetDefault,
  });

  /// Applied by a plain tap and shown as the button's label.
  final ChatBusySendBehavior selected;
  final ValueChanged<ChatBusySendBehavior> onSend;
  final ValueChanged<ChatBusySendBehavior> onSetDefault;
}

typedef _BusySendChoice = ({ChatBusySendBehavior behavior, bool setDefault});

extension _ChatInputBusySendMenu on _ChatInputAreaStateBase {
  /// Long press offers the other behaviors for this one message.
  Widget _withBusySendMenu({required bool enabled, required Widget child}) {
    final available = enabled && widget.busySend != null;
    return TooltipTheme(
      // The tooltip would otherwise compete for the same long press.
      data: TooltipTheme.of(context)
          .copyWith(triggerMode: available ? TooltipTriggerMode.manual : null),
      child: Builder(
        builder: (anchorContext) => GestureDetector(
          onLongPress: available
              ? () => unawaited(_openBusySendMenu(anchorContext))
              : null,
          child: child,
        ),
      ),
    );
  }

  /// Names what send does while a reply runs. A tap changes it, also before
  /// there is a draft; the send button then applies it.
  Widget _buildBusySendSelector(ChatBusySendControl control) {
    final l10n = context.l10n;
    return Builder(
      builder: (anchorContext) => Tooltip(
        message: l10n.settingsBusySendTitle,
        child: TextButton(
          key: const ValueKey('chat-input-busy-send-selector'),
          onPressed: () =>
              unawaited(_openBusySendMenu(anchorContext, chooseOnly: true)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(switch (control.selected) {
                ChatBusySendBehavior.queue => LucideIcons.listPlus,
                ChatBusySendBehavior.steer => LucideIcons.cornerDownRight,
                ChatBusySendBehavior.stopAndSend => LucideIcons.circleStop,
              }, size: 15),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  control.selected.label(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(LucideIcons.chevronsUpDown, size: 13),
            ],
          ),
        ),
      ),
    );
  }

  /// With [chooseOnly] the choice becomes the default and nothing is sent.
  Future<void> _openBusySendMenu(
    BuildContext anchorContext, {
    bool chooseOnly = false,
  }) async {
    final control = widget.busySend!;
    final anchor = glassPopupAnchorFromContext(anchorContext);
    if (anchor == null) return;
    setAuxiliaryPopupVisible(true);
    widget.onPopupVisibilityChanged?.call(true);
    final _BusySendChoice? choice;
    try {
      choice = await showOmniMenu<_BusySendChoice>(
        context: context,
        anchor: anchor,
        preferBelow: false,
        requestFocus: false,
        items: [
          _BusySendMenuEntry(
            selected: control.selected,
            offerDefault: !chooseOnly,
          ),
        ],
      );
    } finally {
      if (mounted) {
        setAuxiliaryPopupVisible(false);
        widget.onPopupVisibilityChanged?.call(false);
      }
    }
    if (!mounted || choice == null) return;
    if (choice.setDefault || chooseOnly) control.onSetDefault(choice.behavior);
    if (chooseOnly) return;
    if (_queuesOnSend) {
      widget.busySend?.onSend(choice.behavior);
    } else if (!widget.isProcessing) {
      // The reply ended while the menu was open: nothing to queue or stop.
      widget.onSendMessage();
    }
  }
}

class _BusySendMenuEntry extends PopupMenuEntry<_BusySendChoice> {
  const _BusySendMenuEntry({
    required this.selected,
    required this.offerDefault,
  });

  final ChatBusySendBehavior selected;

  /// Shows the "Set as default" check beside a choice for one message.
  final bool offerDefault;

  @override
  double get height =>
      OmniMenuStyle.minHeight *
      (ChatBusySendBehavior.values.length + (offerDefault ? 1 : 0));

  @override
  bool represents(_BusySendChoice? value) => false;

  @override
  State<_BusySendMenuEntry> createState() => _BusySendMenuEntryState();
}

class _BusySendMenuEntryState extends State<_BusySendMenuEntry> {
  bool _setDefault = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final behavior in ChatBusySendBehavior.values)
            OmniMenuItem(
              key: ValueKey('chat-busy-send-${behavior.storageValue}'),
              label: behavior.label(l10n),
              subtitle: behavior.description(l10n),
              selected: behavior == widget.selected,
              trailing: behavior == widget.selected
                  ? const Icon(LucideIcons.check)
                  : null,
              onTap: () =>
                  Navigator.of(context)
                      .pop((behavior: behavior, setDefault: _setDefault)),
            ),
          if (widget.offerDefault)
            Semantics(
              checked: _setDefault,
              child: OmniMenuItem(
                key: const ValueKey('chat-busy-send-set-default'),
                label: l10n.chatBusySendSetDefault,
                trailing: Icon(
                  _setDefault ? LucideIcons.squareCheck : LucideIcons.square,
                ),
                onTap: () => setState(() => _setDefault = !_setDefault),
              ),
            ),
        ],
      ),
    );
  }
}
