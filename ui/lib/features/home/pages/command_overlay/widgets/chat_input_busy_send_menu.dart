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

  Future<void> _openBusySendMenu(BuildContext anchorContext) async {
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
        items: [_BusySendMenuEntry(selected: control.selected)],
      );
    } finally {
      if (mounted) {
        setAuxiliaryPopupVisible(false);
        widget.onPopupVisibilityChanged?.call(false);
      }
    }
    if (!mounted || choice == null) return;
    if (choice.setDefault) control.onSetDefault(choice.behavior);
    if (_queuesOnSend) {
      widget.busySend?.onSend(choice.behavior);
    } else if (!widget.isProcessing) {
      // The reply ended while the menu was open: nothing to queue or stop.
      widget.onSendMessage();
    }
  }
}

class _BusySendMenuEntry extends PopupMenuEntry<_BusySendChoice> {
  const _BusySendMenuEntry({required this.selected});

  final ChatBusySendBehavior selected;

  @override
  double get height =>
      OmniMenuStyle.minHeight * (ChatBusySendBehavior.values.length + 1);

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
