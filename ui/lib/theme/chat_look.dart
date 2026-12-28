import 'package:flutter/material.dart';

/// Text scale, density and chat details chosen on the appearance page.
@immutable
class ChatLook {
  const ChatLook({
    this.uiScale = 1,
    this.compact = false,
    this.bubbleRadius = defaultBubbleRadius,
    this.codeScale = 1,
    this.showTokens = true,
    this.showTimes = true,
  });

  static const minUiScale = 0.8;
  static const maxUiScale = 1.4;
  static const minBubbleRadius = 0.0;
  static const maxBubbleRadius = 24.0;
  static const defaultBubbleRadius = 16.0;
  static const minCodeScale = 0.8;
  static const maxCodeScale = 1.5;

  /// Multiplies the Android font size for the whole app.
  final double uiScale;
  final bool compact;
  final double bubbleRadius;

  /// Code block text relative to its shipped size, which follows the chat text.
  final double codeScale;
  final bool showTokens;
  final bool showTimes;

  double get spacingFactor => compact ? 0.5 : 1;

  bool get isDefault => this == const ChatLook();

  ChatLook copyWith({
    double? uiScale,
    bool? compact,
    double? bubbleRadius,
    double? codeScale,
    bool? showTokens,
    bool? showTimes,
  }) => ChatLook(
    uiScale: uiScale ?? this.uiScale,
    compact: compact ?? this.compact,
    bubbleRadius: bubbleRadius ?? this.bubbleRadius,
    codeScale: codeScale ?? this.codeScale,
    showTokens: showTokens ?? this.showTokens,
    showTimes: showTimes ?? this.showTimes,
  );

  /// Limits every number to its slider range, at two decimals so that a
  /// dragged slider can land exactly on the default.
  ChatLook clamped() {
    double limit(double value, double min, double max, double fallback) =>
        value.isFinite ? (value.clamp(min, max) * 100).round() / 100 : fallback;
    return copyWith(
      uiScale: limit(uiScale, minUiScale, maxUiScale, 1),
      bubbleRadius: limit(
        bubbleRadius,
        minBubbleRadius,
        maxBubbleRadius,
        defaultBubbleRadius,
      ),
      codeScale: limit(codeScale, minCodeScale, maxCodeScale, 1),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChatLook &&
      other.uiScale == uiScale &&
      other.compact == compact &&
      other.bubbleRadius == bubbleRadius &&
      other.codeScale == codeScale &&
      other.showTokens == showTokens &&
      other.showTimes == showTimes;

  @override
  int get hashCode => Object.hash(
    uiScale,
    compact,
    bubbleRadius,
    codeScale,
    showTokens,
    showTimes,
  );
}

/// Gives [look] to the chat widgets below and scales their text.
class ChatLookScope extends StatelessWidget {
  const ChatLookScope({super.key, required this.look, required this.child});

  final ChatLook look;
  final Widget child;

  /// The shipped look where no scope exists.
  static ChatLook of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ChatLookData>()?.look ??
      const ChatLook();

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The wrapper stays at scale 1, or a change would remount the whole app.
    return MediaQuery(
      data: look.uiScale == 1
          ? media
          : media.copyWith(
              textScaler: _UiTextScaler(media.textScaler, look.uiScale),
            ),
      child: _ChatLookData(look: look, child: child),
    );
  }
}

class _ChatLookData extends InheritedWidget {
  const _ChatLookData({required this.look, required super.child});

  final ChatLook look;

  @override
  bool updateShouldNotify(_ChatLookData oldWidget) => look != oldWidget.look;
}

/// Keeps Android's non-linear font scaling and multiplies its result.
@immutable
class _UiTextScaler extends TextScaler {
  const _UiTextScaler(this.system, this.factor);

  final TextScaler system;
  final double factor;

  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => system.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is _UiTextScaler &&
      other.system == system &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(system, factor);
}
