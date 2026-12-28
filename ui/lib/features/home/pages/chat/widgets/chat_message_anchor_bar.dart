import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ui/widgets/flclash/elastic_press.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/models/chat_message_model.dart';
import 'package:ui/services/agent_avatar_service.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/agent_avatar.dart';
import 'package:ui/widgets/agent_brand_icon.dart';
import 'package:ui/widgets/glass_popup.dart';
import 'package:ui/widgets/flclash/liquid_glass.dart';

import '../chat_page_models.dart';
import '../utils/agent_run_timeline.dart';

/// 消息锚点：一条可跳转的时间线入口（用户消息 / AI 消息 / Agent 运行组）。
class ChatMessageAnchor {
  const ChatMessageAnchor({
    required this.entryKey,
    required this.isUser,
    required this.preview,
    this.agentId,
  });

  /// 对应 [AgentRunTimelineEntry.key]，用于消息列表跳转。
  final String entryKey;
  final bool isUser;

  /// 锚点头像下方展示的消息首行文字。
  final String preview;

  /// ACP producer identity. Null means a normal Xiaowan assistant message.
  final String? agentId;
}

/// 从消息列表构建锚点（按时间正序，旧→新），与 [buildAgentRunTimelineEntries]
/// 的分组一致：普通用户/AI 文本消息各一个锚点，一次 Agent 运行折叠为一个锚点。
List<ChatMessageAnchor> buildChatMessageAnchors(
  List<ChatMessageModel> messages, {
  Set<String> activeTaskIds = const <String>{},
}) {
  if (messages.isEmpty) {
    return const <ChatMessageAnchor>[];
  }
  final entries = buildAgentRunTimelineEntries(
    List<ChatMessageModel>.from(messages),
    activeTaskIds: activeTaskIds,
  );
  final anchors = <ChatMessageAnchor>[];
  for (final entry in entries) {
    final message = entry.message;
    if (message != null) {
      if (message.type != 1 || (message.user != 1 && message.user != 2)) {
        continue;
      }
      final preview = _firstPreviewLine(message.text);
      if (preview.isEmpty) {
        continue;
      }
      anchors.add(
        ChatMessageAnchor(
          entryKey: entry.key,
          isUser: message.user == 1,
          preview: preview,
          agentId: message.user == 2 ? message.agentId : null,
        ),
      );
      continue;
    }
    final group = entry.group;
    // A dispatched turn that has not produced anything yet has nothing to
    // anchor to.
    if (group == null || group.isEmpty) {
      continue;
    }
    var preview = '';
    for (final visible in group.visibleMessagesNewestFirst) {
      preview = _firstPreviewLine(visible.text);
      if (preview.isNotEmpty) {
        break;
      }
    }
    if (preview.isEmpty) {
      preview = LegacyTextLocalizer.isEnglish ? 'Working…' : '思考中…';
    }
    anchors.add(
      ChatMessageAnchor(
        entryKey: entry.key,
        isUser: false,
        preview: preview,
        agentId: group.agentId,
      ),
    );
  }
  // entries 为新→旧，锚点按时间正序（旧→新）返回。
  return anchors.reversed.toList(growable: false);
}

String _firstPreviewLine(String? text) {
  final normalized = text?.trim() ?? '';
  if (normalized.isEmpty) {
    return '';
  }
  for (final line in normalized.split('\n')) {
    final candidate = line.trim();
    if (candidate.isEmpty) {
      continue;
    }
    // Cherry Studio 的锚点正文取前 50 字符后省略。
    return candidate.length > 50 ? candidate.substring(0, 50) : candidate;
  }
  return '';
}

/// Diameter of the floating button; the message list keeps this much clear.
const double kChatMessageAnchorButtonSize = 34.0;

/// Stable test/accessibility hook for the modal spotlight behind the expanded
/// message-anchor fan.
const ValueKey<String> chatMessageAnchorScrimKey = ValueKey<String>(
  'chat-message-anchor-scrim',
);
const ValueKey<String> chatMessageAnchorSystemBarsScrimKey = ValueKey<String>(
  'chat-message-anchor-system-bars-scrim',
);
const ValueKey<String> chatMessageAnchorStatusBarScrimKey = ValueKey<String>(
  'chat-message-anchor-status-bar-scrim',
);
const ValueKey<String> chatMessageAnchorNavigationBarScrimKey =
    ValueKey<String>('chat-message-anchor-navigation-bar-scrim');

Color chatMessageAnchorScrimColor(BuildContext context) {
  return Colors.black.withValues(alpha: context.isDarkTheme ? 0.64 : 0.46);
}

/// Extends the anchor spotlight into the status-bar and gesture-navigation
/// insets that sit outside the chat page's [SafeArea]. The annotation also
/// switches system foregrounds to light while the dark scrim is visible.
class ChatMessageAnchorSystemBarsScrim extends StatelessWidget {
  const ChatMessageAnchorSystemBarsScrim({super.key, required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final overlayStyle = AppTheme.overlayStyleForBrightness(
      expanded ? Brightness.dark : Theme.of(context).brightness,
    );
    final duration = Duration(milliseconds: expanded ? 360 : 240);
    // AnimatedOpacity's curve is evaluated on forward progress even while its
    // target falls from 1 to 0. easeOut therefore matches the center scrim's
    // reverse controller value transformed by reverseCurve=easeIn.
    const curve = Curves.easeOutCubic;
    final color = chatMessageAnchorScrimColor(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      key: chatMessageAnchorSystemBarsScrimKey,
      value: overlayStyle,
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (viewPadding.top > 0)
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                height: viewPadding.top,
                child: AnimatedOpacity(
                  key: chatMessageAnchorStatusBarScrimKey,
                  opacity: expanded ? 1 : 0,
                  duration: duration,
                  curve: curve,
                  child: ColoredBox(color: color),
                ),
              ),
            if (viewPadding.bottom > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: viewPadding.bottom,
                child: AnimatedOpacity(
                  key: chatMessageAnchorNavigationBarScrimKey,
                  opacity: expanded ? 1 : 0,
                  duration: duration,
                  curve: curve,
                  child: ColoredBox(color: color),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Layout of the open timeline: one row per anchor, stacked above the button
/// with the newest at the bottom. The avatars follow a shallow arc and every
/// label sits beside its own avatar, so no row covers its neighbour. Earlier
/// anchors scroll in by dragging along the rows.
const int _kFanVisibleSlots = 5;
const double _kFanSlotHeight = 42.0;
const double _kFanMinSlotHeight = 28.0;
const double _kFanArcDepth = 16.0;

/// How far left of the button's centre a finger still picks a row.
const double _kFanHitWidth = 264.0;
const double _kFanHitOverhang = 32.0;

/// Half the canvas side; the button's centre is the centre of the canvas.
const double _kFanCanvasExtent = 272.0;
const double _kAnchorLabelMaxWidth = 196.0;

const double _kAnchorAvatarSize = 26.0;

/// Cherry Studio dock 放大：按角向距离（槽位单位）线性衰减。
const double _kAnchorMagnifyScale = 0.32;
const double _kAnchorMagnifySpanSlots = 1.15;

/// Cherry Studio MessageAnchorLine 的过渡曲线 cubic-bezier(0.25, 1, 0.5, 1)。
const Cubic _kAnchorEaseOutQuart = Cubic(0.25, 1, 0.5, 1);

/// 发散动画：相邻槽位的错峰步长与单个锚点的动画区间跨度。
const double _kFanStaggerStep = 0.07;
const double _kFanStaggerMaxStart = 0.42;
const double _kFanRevealSpan = 0.58;

/// 静态透明度：沿弧离最新锚点越远（越早的消息）越淡（Cherry 的距离梯度）。
const double _kFanIdleOpacityStep = 0.11;
const double _kFanIdleOpacityFloor = 0.5;

/// 悬浮在聊天输入框右上角的消息锚点导航：
/// 点击 gallery-vertical-end 按钮后，锚点在按钮上方逐行展开
/// （每行为首行文字 + 消息头像），最早的在最上，最新的紧邻按钮。
/// 点按锚点平滑跳转到对应消息；锚点多于一屏时可上下拖动翻阅更早的历史。
///也支持长按按钮后直接滑到锚点上，就近锚点 dock 式放大，松手即跳转。
class ChatMessageAnchorBar extends StatefulWidget {
  const ChatMessageAnchorBar({
    super.key,
    required this.messages,
    required this.activeAgentTurnIds,
    required this.conversationSignature,
    required this.bottomInset,
    required this.visible,
    required this.onJumpToEntry,
    this.scrollController,
    this.onExpandedChanged,
  });

  /// How long the button stays over older messages after the last scroll.
  @visibleForTesting
  static const restDelay = Duration(milliseconds: 1500);

  final List<ChatMessageModel> messages;
  final Set<String> activeAgentTurnIds;

  /// 会话/模式标识，变化时立即收起面板。
  final String conversationSignature;

  /// 按钮底边距 Stack 底部的距离（含 composer 与其上方条带的高度，
  /// 由父层逐帧传入，随键盘升降保持贴合）。
  final double bottomInset;
  final bool visible;
  final Future<bool> Function(String entryKey) onJumpToEntry;

  /// The message list. Its end keeps room for the button; further up the
  /// button would cover a message, so there it only shows around a scroll.
  final ScrollController? scrollController;

  /// 面板展开态变化回调（展开为 true）。父层据此在展开期间关闭 Scaffold 抽屉的
  /// 边缘侧滑手势，避免展开锚点后从左往右轻滑误触发 home_drawer。
  final ValueChanged<bool>? onExpandedChanged;

  @override
  State<ChatMessageAnchorBar> createState() => _ChatMessageAnchorBarState();
}

class _ChatMessageAnchorBarState extends State<ChatMessageAnchorBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expandController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    reverseDuration: const Duration(milliseconds: 240),
  );
  late final Animation<double> _scrimOpacity = CurvedAnimation(
    parent: _expandController,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  final GlobalKey _fanBoxKey = GlobalKey();

  bool _expanded = false;
  bool _restingOverMessages = false;
  Timer? _restTimer;
  bool _buttonPressed = false;
  bool _dragSelecting = false;

  /// 手指所在的槽位坐标，null 表示未在选择。
  double? _dragSlotPosition;
  int? _activeDragIndex;

  /// 滚动量（槽位单位）。锚点按时间正序排列（index 0 最早），
  /// item i 落在槽位 i - _ringScroll：取最大值时最新的一屏锚点可见（默认），
  /// 减小滚动量则露出更早的锚点。
  double _ringScroll = 0;
  double? _panLastSlotPosition;

  ObservableChatMessageList? _observableMessages;
  List<ChatMessageAnchor> _anchorsCache = const <ChatMessageAnchor>[];
  List<ChatMessageModel>? _anchorsCacheSource;
  int _anchorsCacheRevision = -1;
  int _anchorsCacheLength = -1;
  Set<String>? _anchorsCacheTaskIds;

  @override
  void initState() {
    super.initState();
    _bindObservableMessages(widget.messages);
    widget.scrollController?.addListener(_handleScroll);
    AgentAvatarService.ensureLoaded();
  }

  @override
  void didUpdateWidget(covariant ChatMessageAnchorBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bindObservableMessages(widget.messages);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_handleScroll);
      widget.scrollController?.addListener(_handleScroll);
      _showAgain();
    }
    if (oldWidget.conversationSignature != widget.conversationSignature) {
      _collapseImmediately();
    } else if (!widget.visible && _expanded) {
      _setExpanded(false);
    }
  }

  @override
  void dispose() {
    // 展开态被拆除时补发一次收起，避免父层的抽屉侧滑一直被关闭。
    if (_expanded) {
      final callback = widget.onExpandedChanged;
      if (callback != null) {
        SchedulerBinding.instance.addPostFrameCallback((_) => callback(false));
      }
    }
    widget.scrollController?.removeListener(_handleScroll);
    _restTimer?.cancel();
    _observableMessages?.removeListener(_handleObservableMessagesChanged);
    _expandController.dispose();
    super.dispose();
  }

  void _showAgain() {
    _restTimer?.cancel();
    _restTimer = null;
    if (!_restingOverMessages) {
      return;
    }
    _restingOverMessages = false;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // The list corrected its position while it was laid out.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else {
      setState(() {});
    }
  }

  void _handleScroll() {
    _showAgain();
    _restTimer = Timer(ChatMessageAnchorBar.restDelay, () {
      final positions = widget.scrollController?.positions ?? const [];
      if (!mounted ||
          positions.length != 1 ||
          positions.single.extentAfter <= kChatMessageAnchorButtonSize / 2) {
        return;
      }
      setState(() => _restingOverMessages = true);
    });
  }

  /// 通知父层展开态变化。build 阶段（如 didUpdateWidget）触发时延后到帧末，
  /// 避免在父层 build 期间同步调用其 setState。
  void _notifyExpandedChanged(bool value) {
    final callback = widget.onExpandedChanged;
    if (callback == null) {
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          callback(value);
        }
      });
    } else {
      callback(value);
    }
  }

  void _bindObservableMessages(List<ChatMessageModel> messages) {
    final nextObservable = messages is ObservableChatMessageList
        ? messages
        : null;
    if (identical(_observableMessages, nextObservable)) {
      return;
    }
    _observableMessages?.removeListener(_handleObservableMessagesChanged);
    _observableMessages = nextObservable;
    _observableMessages?.addListener(_handleObservableMessagesChanged);
  }

  void _handleObservableMessagesChanged() {
    if (!mounted) {
      return;
    }
    // 流式追加正文属于 content 级变更，不影响锚点结构，跳过重建。
    if (_observableMessages?.lastMutationKind ==
        ChatMessageListMutationKind.content) {
      return;
    }
    setState(() {});
    if (_expanded && _resolveAnchors().isEmpty) {
      _setExpanded(false);
    }
  }

  List<ChatMessageAnchor> _resolveAnchors() {
    final source = widget.messages;
    final observable = source is ObservableChatMessageList ? source : null;
    final revision = observable?.structureRevision ?? -1;
    // observable 源按 structureRevision 判缓存；普通 List 源按实例 + 长度
    // 兜底（该路径只出现在会话 runtime 建立前，通常为空列表）。
    if (identical(_anchorsCacheSource, source) &&
        _anchorsCacheRevision == revision &&
        _anchorsCacheLength == source.length &&
        setEquals(_anchorsCacheTaskIds, widget.activeAgentTurnIds)) {
      return _anchorsCache;
    }
    final anchors = buildChatMessageAnchors(
      source,
      activeTaskIds: widget.activeAgentTurnIds,
    );
    _anchorsCache = anchors;
    _anchorsCacheSource = source;
    _anchorsCacheRevision = revision;
    _anchorsCacheLength = source.length;
    _anchorsCacheTaskIds = Set<String>.from(widget.activeAgentTurnIds);
    return anchors;
  }

  double get _maxRingScroll {
    final anchorCount = _resolveAnchors().length;
    return math.max(0, anchorCount - _kFanVisibleSlots).toDouble();
  }

  void _setExpanded(bool next) {
    if (_expanded == next) {
      return;
    }
    setState(() {
      _expanded = next;
      if (next) {
        // 默认露出最新的一屏锚点（时间正序，最新在最下一行）。
        _ringScroll = _maxRingScroll;
      } else {
        _clearDragState(notify: false);
      }
    });
    if (next) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
    _notifyExpandedChanged(next);
  }

  void _collapseImmediately() {
    final wasExpanded = _expanded;
    _clearDragState(notify: false);
    _expanded = false;
    _ringScroll = 0;
    _expandController.value = 0;
    if (wasExpanded) {
      _notifyExpandedChanged(false);
    }
  }

  void _clearDragState({bool notify = true}) {
    if (!_dragSelecting &&
        _dragSlotPosition == null &&
        _activeDragIndex == null) {
      return;
    }
    void reset() {
      _dragSelecting = false;
      _dragSlotPosition = null;
      _activeDragIndex = null;
    }

    if (notify && mounted) {
      setState(reset);
    } else {
      reset();
    }
  }

  Future<void> _jumpToAnchor(ChatMessageAnchor anchor) async {
    HapticFeedback.lightImpact();
    _setExpanded(false);
    await widget.onJumpToEntry(anchor.entryKey);
  }

  // ==================== Slot geometry ====================

  /// The button's centre on the canvas.
  static const Offset _fanCenter = Offset(_kFanCanvasExtent, _kFanCanvasExtent);

  /// Row height, reduced when the keyboard leaves little room above the button.
  double _slotHeight = _kFanSlotHeight;

  /// Slot 0 is the top row and the last slot is next to the button.
  Offset _slotCenter(double slotPosition) {
    final along = (slotPosition / (_kFanVisibleSlots - 1)).clamp(0.0, 1.0);
    return _fanCenter +
        Offset(
          -_kFanArcDepth * math.sin(along * math.pi),
          -(_kFanVisibleSlots - slotPosition) * _slotHeight,
        );
  }

  /// 锚点 index 当前所在的槽位坐标（受滚动量影响）。
  double _slotPositionOf(int index) => index - _ringScroll + _emptySlots;

  /// Rows left free at the top, so that a few anchors sit next to the button.
  int get _emptySlots =>
      math.max(0, _kFanVisibleSlots - _resolveAnchors().length);

  /// The slot under a finger, and whether the finger is on the rows at all.
  ({double slotPosition, bool onRows}) _fingerSlot(Offset canvasLocal) {
    final v = canvasLocal - _fanCenter;
    final slotPosition = _kFanVisibleSlots + v.dy / _slotHeight;
    return (
      slotPosition: slotPosition,
      onRows:
          v.dx >= -_kFanHitWidth &&
          v.dx <= _kFanHitOverhang &&
          slotPosition >= -1 &&
          slotPosition <= _kFanVisibleSlots - 0.5,
    );
  }

  // ==================== 长按 + 滑动选择 ====================

  void _handleButtonLongPressStart(LongPressStartDetails details) {
    HapticFeedback.mediumImpact();
    setState(() {
      _dragSelecting = true;
    });
    _setExpanded(true);
    _updateDragSelection(details.globalPosition);
  }

  void _handleButtonLongPressMove(LongPressMoveUpdateDetails details) {
    if (!_dragSelecting || !_expanded) {
      return;
    }
    _updateDragSelection(details.globalPosition);
  }

  void _handleButtonLongPressEnd(LongPressEndDetails details) {
    if (!_dragSelecting) {
      return;
    }
    final anchors = _resolveAnchors();
    final activeIndex = _activeDragIndex;
    if (activeIndex != null &&
        activeIndex >= 0 &&
        activeIndex < anchors.length) {
      unawaited(_jumpToAnchor(anchors[activeIndex]));
    }
    _clearDragState();
  }

  void _handleButtonLongPressCancel() {
    _clearDragState();
  }

  void _updateDragSelection(Offset globalPosition) {
    final fanBox =
        findActiveRenderObject(_fanBoxKey.currentContext) as RenderBox?;
    if (fanBox == null || !fanBox.hasSize) {
      return;
    }
    final finger = _fingerSlot(fanBox.globalToLocal(globalPosition));
    if (!finger.onRows) {
      if (_dragSlotPosition != null || _activeDragIndex != null) {
        setState(() {
          _dragSlotPosition = null;
          _activeDragIndex = null;
        });
      }
      return;
    }
    var slotPosition = finger.slotPosition;
    var nextRingScroll = _ringScroll;
    // 手指滑过首尾两行时带动列表滚动，长按一次即可翻阅整段历史。
    const lowerEdge = 0.3;
    final upperEdge = _kFanVisibleSlots - 1 - 0.3;
    if (slotPosition < lowerEdge) {
      nextRingScroll += (slotPosition - lowerEdge) * 0.38;
    } else if (slotPosition > upperEdge) {
      nextRingScroll += (slotPosition - upperEdge) * 0.38;
    }
    nextRingScroll = nextRingScroll.clamp(0.0, _maxRingScroll);
    slotPosition = slotPosition.clamp(-0.6, _kFanVisibleSlots - 1 + 0.6);
    final anchors = _resolveAnchors();
    final indexPosition = slotPosition + nextRingScroll - _emptySlots;
    final nearestIndex = indexPosition.round();
    final nextIndex =
        (nearestIndex >= 0 &&
            nearestIndex < anchors.length &&
            (indexPosition - nearestIndex).abs() <= 0.55)
        ? nearestIndex
        : null;
    if (_dragSlotPosition == slotPosition &&
        _activeDragIndex == nextIndex &&
        nextRingScroll == _ringScroll) {
      return;
    }
    if (nextIndex != _activeDragIndex && nextIndex != null) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _dragSlotPosition = slotPosition;
      _activeDragIndex = nextIndex;
      _ringScroll = nextRingScroll;
    });
  }

  // ==================== 滚动（普通拖动） ====================

  void _handleFanPanStart(DragStartDetails details) {
    final fanBox =
        findActiveRenderObject(_fanBoxKey.currentContext) as RenderBox?;
    if (fanBox == null || !fanBox.hasSize) {
      return;
    }
    final finger = _fingerSlot(fanBox.globalToLocal(details.globalPosition));
    // 只有从锚点行上起手才滚动，避免误吞面板附近的普通滑动。
    _panLastSlotPosition = finger.onRows ? finger.slotPosition : null;
  }

  void _handleFanPanUpdate(DragUpdateDetails details) {
    final fanBox =
        findActiveRenderObject(_fanBoxKey.currentContext) as RenderBox?;
    if (fanBox == null || !fanBox.hasSize) {
      return;
    }
    final finger = _fingerSlot(fanBox.globalToLocal(details.globalPosition));
    final last = _panLastSlotPosition;
    if (last == null || _maxRingScroll <= 0) {
      return;
    }
    _panLastSlotPosition = finger.slotPosition;
    // 跟手：被抓住的锚点跟着手指走。
    final next = (_ringScroll + (last - finger.slotPosition)).clamp(
      0.0,
      _maxRingScroll,
    );
    if (next != _ringScroll) {
      setState(() => _ringScroll = next);
    }
  }

  void _handleFanPanEnd(DragEndDetails details) {
    _panLastSlotPosition = null;
    // 松手后对齐到整数槽位，避免停在半行上。
    final snapped = _ringScroll.roundToDouble().clamp(0.0, _maxRingScroll);
    if (snapped != _ringScroll) {
      setState(() => _ringScroll = snapped);
    }
  }

  // ==================== 动画取值 ====================

  /// 单个槽位在发散动画中的进度：离按钮正上方越近越先出场
  /// （收起时反向先吸回），曲线用 Cherry 的 easeOutQuart。
  double _slotRevealProgress(double slotPosition, double controllerValue) {
    final clamped = slotPosition.clamp(0.0, _kFanVisibleSlots + 1.0);
    final start = math.min(clamped * _kFanStaggerStep, _kFanStaggerMaxStart);
    final end = math.min(start + _kFanRevealSpan, 1.0);
    final local = ((controllerValue - start) / (end - start)).clamp(0.0, 1.0);
    return _kAnchorEaseOutQuart.transform(local);
  }

  /// 静止透明度：沿弧离最新锚点越远（越早）越淡；
  /// 滑动选择时改用 Cherry 的 0.5 + p。
  double _restingOpacity(int index, double slotPosition) {
    final drag = _dragSlotPosition;
    if (drag != null) {
      final p = _magnifyFactor(index);
      return (0.5 + p).clamp(0.5, 1.0);
    }
    final newestSlot = _slotPositionOf(_resolveAnchors().length - 1);
    final stepsFromNewest = math.max(0, newestSlot - slotPosition);
    return math.max(
      _kFanIdleOpacityFloor,
      1.0 - stepsFromNewest * _kFanIdleOpacityStep,
    );
  }

  /// 越过首尾两行的锚点渐隐（滚动时露出/收起的过渡）。
  double _edgeFade(double slotPosition) {
    const fadeSpan = 0.55;
    if (slotPosition < 0) {
      return (1 + slotPosition / fadeSpan).clamp(0.0, 1.0);
    }
    final overshoot = slotPosition - (_kFanVisibleSlots - 1);
    if (overshoot > 0) {
      return (1 - overshoot / fadeSpan).clamp(0.0, 1.0);
    }
    return 1;
  }

  double _magnifyFactor(int index) {
    final drag = _dragSlotPosition;
    if (drag == null) {
      return 0;
    }
    final distance = (drag - _slotPositionOf(index)).abs();
    return math.max(0, 1 - distance / _kAnchorMagnifySpanSlots);
  }

  // ==================== 构建 ====================

  @override
  Widget build(BuildContext context) {
    final anchors = _resolveAnchors();
    final showButton =
        widget.visible &&
        anchors.isNotEmpty &&
        (_expanded || !_restingOverMessages);
    return LayoutBuilder(
      builder: (context, constraints) {
        final room =
            constraints.maxHeight -
            widget.bottomInset -
            kChatMessageAnchorButtonSize / 2;
        _slotHeight = (room / (_kFanVisibleSlots + 0.5)).clamp(
          _kFanMinSlotHeight,
          _kFanSlotHeight,
        );
        return _buildLayers(anchors, showButton);
      },
    );
  }

  Widget _buildLayers(List<ChatMessageAnchor> anchors, bool showButton) {
    return Stack(
      children: [
        // 始终挂载，避免长按展开时插入前置 child 打断按钮的手势流。
        // 遮罩位于扇形锚点和入口按钮之后，因此只有这两部分保持前景亮度。
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !_expanded,
            child: FadeTransition(
              key: chatMessageAnchorScrimKey,
              opacity: _scrimOpacity,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _setExpanded(false),
                child: ColoredBox(color: chatMessageAnchorScrimColor(context)),
              ),
            ),
          ),
        ),
        // 锚点画布：以按钮为中心，锚点行位于其上方。
        Positioned(
          right: 24 + kChatMessageAnchorButtonSize / 2 - _kFanCanvasExtent,
          bottom:
              widget.bottomInset +
              kChatMessageAnchorButtonSize / 2 -
              _kFanCanvasExtent,
          width: _kFanCanvasExtent * 2,
          height: _kFanCanvasExtent * 2,
          child: IgnorePointer(
            ignoring: !_expanded,
            child: _buildFanCanvas(anchors),
          ),
        ),
        Positioned(
          right: 24,
          bottom: widget.bottomInset,
          child: IgnorePointer(
            ignoring: !showButton,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: showButton ? 1 : 0, end: showButton ? 1 : 0),
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              builder: (context, opacity, child) => LiquidGlassFade(
                opacity: AlwaysStoppedAnimation(opacity),
                child: child,
              ),
              child: _buildAnchorButton(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFanCanvas(List<ChatMessageAnchor> anchors) {
    return AnimatedBuilder(
      animation: _expandController,
      builder: (context, _) {
        final children = <Widget>[];
        Widget? activeChild;
        if (_expandController.value > 0.001) {
          for (var index = 0; index < anchors.length; index++) {
            final slotPosition = _slotPositionOf(index);
            // 只构建可见行附近的锚点。
            if (slotPosition < -1.2 || slotPosition > _kFanVisibleSlots + 0.2) {
              continue;
            }
            final item = _buildFanItem(index, anchors[index], slotPosition);
            if (_activeDragIndex == index && _dragSlotPosition != null) {
              activeChild = item;
            } else {
              children.add(item);
            }
          }
          if (activeChild != null) {
            // 选中锚点置于最上层，放大与展开的标签不被相邻锚点遮挡。
            children.add(activeChild);
          }
        }
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: _handleFanPanStart,
          onPanUpdate: _handleFanPanUpdate,
          onPanEnd: _handleFanPanEnd,
          child: SizedBox.expand(
            child: Stack(
              key: _fanBoxKey,
              clipBehavior: Clip.none,
              children: children,
            ),
          ),
        );
      },
    );
  }

  Widget _buildFanItem(
    int index,
    ChatMessageAnchor anchor,
    double slotPosition,
  ) {
    final reveal = _slotRevealProgress(slotPosition, _expandController.value);
    if (reveal <= 0.001) {
      return const SizedBox.shrink();
    }
    // Each row rises out of the button towards its own slot.
    final center = Offset.lerp(_fanCenter, _slotCenter(slotPosition), reveal)!;
    final opacity =
        (reveal *
                _restingOpacity(index, slotPosition) *
                _edgeFade(slotPosition))
            .clamp(0.0, 1.0);
    if (opacity <= 0.004) {
      return const SizedBox.shrink();
    }
    final magnify = _magnifyFactor(index);
    final active = _dragSlotPosition != null && _activeDragIndex == index;
    // 放大量直接跟随手指的角向距离（macOS Dock 式直出），不做 active 突变。
    final scale = (0.35 + 0.65 * reveal) * (1 + _kAnchorMagnifyScale * magnify);
    return Positioned(
      right: _kFanCanvasExtent * 2 - center.dx - _kAnchorAvatarSize / 2,
      top: center.dy - _slotHeight / 2,
      height: _slotHeight,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.centerRight,
          child: _buildAnchorItemContent(anchor, active: active),
        ),
      ),
    );
  }

  Widget _buildAnchorItemContent(
    ChatMessageAnchor anchor, {
    required bool active,
  }) {
    final palette = context.omniPalette;
    final isDark = context.isDarkTheme;
    final labelBackground = active
        ? palette.accentPrimary.withValues(alpha: isDark ? 0.96 : 0.94)
        : palette.surfacePrimary.withValues(alpha: isDark ? 0.94 : 0.96);
    final inactiveLabelBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : palette.borderStrong.withValues(alpha: 0.78);
    final labelBorder = active
        ? palette.accentPrimary.withValues(alpha: isDark ? 0.54 : 0.42)
        : inactiveLabelBorder;
    final labelShadow = Colors.black.withValues(alpha: isDark ? 0.36 : 0.16);
    final labelColor = active
        ? _foregroundForFill(palette.accentPrimary)
        : palette.textPrimary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(_jumpToAnchor(anchor)),
      child: Row(
        // The avatars form the line above the button in every language.
        textDirection: TextDirection.ltr,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 锚点会压在聊天内容上方，标签需要足够实的底色来和正文分层。
          Container(
            constraints: const BoxConstraints(maxWidth: _kAnchorLabelMaxWidth),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: labelBackground,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: labelBorder, width: 0.6),
              boxShadow: [
                BoxShadow(
                  color: labelShadow,
                  blurRadius: active ? 10 : 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Text(
              anchor.preview,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                height: 1.25,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: labelColor,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildAnchorAvatar(anchor),
        ],
      ),
    );
  }

  Widget _buildAnchorAvatar(ChatMessageAnchor anchor) {
    if (anchor.isUser) {
      final palette = context.omniPalette;
      final isDark = context.isDarkTheme;
      return Container(
        width: _kAnchorAvatarSize,
        height: _kAnchorAvatarSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark
              ? palette.surfacePrimary.withValues(alpha: 0.58)
              : Colors.white.withValues(alpha: 0.96),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.14),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(LucideIcons.user, size: 15, color: palette.textSecondary),
      );
    }
    final agentId = anchor.agentId?.trim() ?? '';
    if (agentId.isNotEmpty && agentId != 'xiaowan-acp') {
      return AgentBrandIcon(agentId: agentId, size: _kAnchorAvatarSize);
    }
    return ValueListenableBuilder<AgentAvatarState>(
      valueListenable: AgentAvatarService.avatarStateNotifier,
      builder: (context, state, _) => AgentAvatarCircle(
        state: state,
        size: _kAnchorAvatarSize,
        showBorder: false,
      ),
    );
  }

  Widget _buildAnchorButton() {
    final palette = context.omniPalette;
    final glass = LiquidGlassScope.of(context);
    return FlClashElasticPress(
      enabled: glass,
      child: Listener(
        onPointerDown: (_) => _setButtonPressed(true),
        onPointerUp: (_) => _setButtonPressed(false),
        onPointerCancel: (_) => _setButtonPressed(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _setExpanded(!_expanded),
          onLongPressStart: _handleButtonLongPressStart,
          onLongPressMoveUpdate: _handleButtonLongPressMove,
          onLongPressEnd: _handleButtonLongPressEnd,
          onLongPressCancel: _handleButtonLongPressCancel,
          child: AnimatedScale(
            scale: !glass && _buttonPressed ? 0.90 : 1,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: AnimatedBuilder(
              animation: _expandController,
              builder: (context, _) {
                final t = _expandController.value.clamp(0.0, 1.0);
                return _buildButtonSurface(
                  expansion: t,
                  child: Center(
                    child: Icon(
                      LucideIcons.galleryVerticalEnd,
                      size: 16,
                      color: Color.lerp(
                        palette.textTertiary,
                        palette.accentPrimary,
                        t,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _setButtonPressed(bool pressed) {
    // A held pointer can still deliver its release after this route is gone.
    if (mounted && _buttonPressed != pressed) {
      setState(() => _buttonPressed = pressed);
    }
  }

  Widget _buildButtonSurface({
    required Widget child,
    required double expansion,
  }) {
    final palette = context.omniPalette;
    if (LiquidGlassScope.of(context)) {
      return SizedBox.square(
        dimension: kChatMessageAnchorButtonSize,
        child: LiquidGlass(
          style: LiquidGlassStyle.regular(Theme.of(context).colorScheme),
          clipper: const ShapeBorderClipper(shape: CircleBorder()),
          pressed: _buttonPressed,
          child: child,
        ),
      );
    }
    return Container(
      width: kChatMessageAnchorButtonSize,
      height: kChatMessageAnchorButtonSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color.lerp(
          palette.surfacePrimary,
          palette.surfaceElevated,
          expansion,
        ),
        border: Border.all(color: palette.borderSubtle, width: 0.5),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  static Color _foregroundForFill(Color fill) {
    final whiteContrast = _contrastRatio(fill, Colors.white);
    final darkContrast = _contrastRatio(fill, const Color(0xFF101418));
    return whiteContrast >= darkContrast
        ? Colors.white
        : const Color(0xFF101418);
  }

  static double _contrastRatio(Color a, Color b) {
    final aLuminance = a.computeLuminance();
    final bLuminance = b.computeLuminance();
    final lighter = math.max(aLuminance, bLuminance);
    final darker = math.min(aLuminance, bLuminance);
    return (lighter + 0.05) / (darker + 0.05);
  }
}
