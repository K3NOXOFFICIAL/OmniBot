import 'package:flutter/material.dart';

/// Scrolls as iOS does on every platform: content coasts on, follows the
/// finger past its ends with growing resistance, and springs back.
///
/// A list that clamps on purpose, as the chat does at its latest message, keeps
/// Android's stretch from [MaterialScrollBehavior].
class OmniScrollBehavior extends MaterialScrollBehavior {
  const OmniScrollBehavior();

  static const _physics = BouncingScrollPhysics(
    parent: RangeMaintainingScrollPhysics(),
  );

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => _physics;
}
