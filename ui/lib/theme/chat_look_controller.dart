import 'package:flutter_riverpod/legacy.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/chat_look.dart';

final chatLookProvider = StateNotifierProvider<ChatLookController, ChatLook>(
  (ref) => ChatLookController(),
);

class ChatLookController extends StateNotifier<ChatLook> {
  static const uiScaleKey = 'look_ui_scale';
  static const compactKey = 'look_compact';
  static const bubbleRadiusKey = 'look_bubble_radius';
  static const codeScaleKey = 'look_code_scale';
  static const showTokensKey = 'look_show_tokens';
  static const showTimesKey = 'look_show_times';

  ChatLookController() : super(_read());

  static ChatLook _read() {
    try {
      return const ChatLook()
          .copyWith(
            uiScale: StorageService.getDouble(uiScaleKey),
            compact: StorageService.getBool(compactKey),
            bubbleRadius: StorageService.getDouble(bubbleRadiusKey),
            codeScale: StorageService.getDouble(codeScaleKey),
            showTokens: StorageService.getBool(showTokensKey),
            showTimes: StorageService.getBool(showTimesKey),
          )
          .clamped();
    } catch (_) {
      // Match startup's fail-open storage behavior; the default remains usable.
      return const ChatLook();
    }
  }

  Future<void> reset() => update(const ChatLook());

  Future<void> update(ChatLook look) async {
    final next = look.clamped();
    if (state == next) return;
    state = next;
    await StorageService.setDouble(uiScaleKey, next.uiScale);
    await StorageService.setBool(compactKey, next.compact);
    await StorageService.setDouble(bubbleRadiusKey, next.bubbleRadius);
    await StorageService.setDouble(codeScaleKey, next.codeScale);
    await StorageService.setBool(showTokensKey, next.showTokens);
    await StorageService.setBool(showTimesKey, next.showTimes);
  }
}
