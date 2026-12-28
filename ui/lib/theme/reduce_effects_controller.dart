import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/liquid_glass_controller.dart';

/// "Reduce effects": glass/blur off and reduced motion on, app-wide.
///
/// It never rewrites the user's own liquid glass setting; the effective
/// setting is derived, so switching it off brings that choice back.
final reduceEffectsProvider =
    StateNotifierProvider<ReduceEffectsController, bool>(
      (ref) => ReduceEffectsController(),
    );

final effectiveLiquidGlassSettingsProvider = Provider<LiquidGlassSettings>((
  ref,
) {
  final glass = ref.watch(liquidGlassSettingsProvider);
  if (!ref.watch(reduceEffectsProvider)) return glass;
  return LiquidGlassSettings(enabled: false, quality: glass.quality);
});

class ReduceEffectsController extends StateNotifier<bool> {
  static const enabledKey = 'reduce_effects_enabled';

  ReduceEffectsController() : super(_read());

  static bool _read() {
    try {
      return StorageService.getBool(enabledKey, defaultValue: false) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (state == enabled) return;
    state = enabled;
    await StorageService.setBool(enabledKey, enabled);
  }
}

/// Feeds the existing `MediaQuery.disableAnimations` checks.
class ReduceEffectsMotionScope extends StatelessWidget {
  const ReduceEffectsMotionScope({
    super.key,
    required this.reduce,
    required this.child,
  });

  final bool reduce;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!reduce) return child;
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(disableAnimations: true),
      child: child,
    );
  }
}
