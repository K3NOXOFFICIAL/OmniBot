import 'package:flutter/foundation.dart';

/// Whether the Flutter performance overlay shows. It lives in memory only, so
/// an app restart turns it off again.
final ValueNotifier<bool> performanceOverlayNotifier = ValueNotifier(false);
