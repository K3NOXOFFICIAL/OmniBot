import 'package:flutter/material.dart';
import 'package:ui/theme/theme_context.dart';

/// Shared surface veil behind floating top bars (`OmniRootToolbar`,
/// `CommonAppBar`, `HomeSearchHeader`).
///
/// A plain gradient on purpose: a backdrop blur here ran again on every frame
/// of a scroll or a tab change, twice while two pages were visible, and took
/// more than half of the raster time, under a veil that hid nearly all of it.
class OmniTopBarBackdrop extends StatelessWidget {
  const OmniTopBarBackdrop({super.key});

  /// Extra distance below the toolbar height over which the veil feathers
  /// smoothly down to fully transparent.
  static const double fadeOverflow = 16;

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    final isDark = context.isDarkTheme;
    final base = palette.pageBackground;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Solid down to the title's lower edge, so content that scrolls
          // under the bar cannot be read through the title.
          stops: const [0.0, 0.30, 0.62, 0.76, 0.87, 0.95, 1.0],
          colors: [
            base,
            base,
            base.withValues(alpha: 0.98),
            base.withValues(alpha: isDark ? 0.72 : 0.68),
            base.withValues(alpha: isDark ? 0.22 : 0.20),
            base.withValues(alpha: isDark ? 0.06 : 0.05),
            base.withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }
}
