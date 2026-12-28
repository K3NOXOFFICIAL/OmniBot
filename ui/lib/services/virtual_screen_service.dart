import 'dart:async';

import 'package:flutter/services.dart';

/// An app on the blocked list. The user cannot remove a [locked] entry.
class VirtualScreenApp {
  const VirtualScreenApp({
    required this.packageName,
    required this.label,
    this.locked = false,
  });

  final String packageName;
  final String label;
  final bool locked;

  /// Skips entries without a package name.
  static List<VirtualScreenApp> listFrom(Object? value) => [
    if (value is List)
      for (final entry in value)
        if (entry is Map)
          if (_text(entry['packageName']) case final packageName?)
            VirtualScreenApp(
              packageName: packageName,
              label: _text(entry['label']) ?? packageName,
              locked: entry['locked'] == true,
            ),
  ];
}

/// See docs/VSCREEN.md. A missing field gets its safe default.
class VirtualScreenState {
  const VirtualScreenState({
    this.enabled = false,
    this.available = false,
    this.availabilityCode,
    this.availabilityMessage,
    this.open = false,
    this.width = 0,
    this.height = 0,
    this.foregroundPackage,
    this.foregroundLabel,
    this.owner,
    this.userControl = false,
    this.lastAction,
    this.lastActionAt,
    this.blocked = const [],
  });

  factory VirtualScreenState.fromMap(Map<dynamic, dynamic> map) {
    final lastActionAt = _integer(map['lastActionAt']);
    return VirtualScreenState(
      enabled: map['enabled'] == true,
      available: map['available'] == true,
      availabilityCode: _text(map['availabilityCode']),
      availabilityMessage: _text(map['availabilityMessage']),
      open: map['open'] == true,
      width: _integer(map['width']),
      height: _integer(map['height']),
      foregroundPackage: _text(map['foregroundPackage']),
      foregroundLabel: _text(map['foregroundLabel']),
      owner: _text(map['owner']),
      userControl: map['userControl'] == true,
      lastAction: _text(map['lastAction']),
      lastActionAt: lastActionAt > 0
          ? DateTime.fromMillisecondsSinceEpoch(lastActionAt)
          : null,
      blocked: VirtualScreenApp.listFrom(map['blocked']),
    );
  }

  final bool enabled;
  final bool available;
  final String? availabilityCode;
  final String? availabilityMessage;
  final bool open;

  /// Size of the display in pixels; 0 while unknown.
  final int width;
  final int height;
  final String? foregroundPackage;
  final String? foregroundLabel;
  final String? owner;
  final bool userControl;
  final String? lastAction;
  final DateTime? lastActionAt;
  final List<VirtualScreenApp> blocked;

  bool get foregroundBlocked =>
      blocked.any((app) => app.packageName == foregroundPackage);
}

class VirtualScreenCapture {
  const VirtualScreenCapture({
    required this.jpeg,
    required this.width,
    required this.height,
  });

  final Uint8List jpeg;
  final int width;
  final int height;
}

enum VirtualScreenKey {
  back('BACK'),
  home('HOME'),
  enter('ENTER'),
  delete('DELETE'),
  recents('RECENTS');

  const VirtualScreenKey(this.wireName);

  final String wireName;
}

/// Errors arrive as [PlatformException] with the codes of the contract.
class VirtualScreenService {
  static const channel = MethodChannel('cn.com.omnimind.bot/VirtualScreen');
  static const blockedAppCode = 'blocked_app';

  static final StreamController<VirtualScreenState> _changes =
      StreamController<VirtualScreenState>.broadcast(
        onListen: () => channel.setMethodCallHandler(_onNativeCall),
        onCancel: () => channel.setMethodCallHandler(null),
      );

  static Stream<VirtualScreenState> get changes => _changes.stream;

  static Future<void> _onNativeCall(MethodCall call) async {
    final arguments = call.arguments;
    if (call.method != 'onStateChanged' || arguments is! Map) return;
    final state = arguments['state'];
    _changes.add(VirtualScreenState.fromMap(state is Map ? state : arguments));
  }

  static Future<VirtualScreenState> _state(
    String method, [
    Map<String, Object?>? arguments,
  ]) async => VirtualScreenState.fromMap(
    await channel.invokeMapMethod<dynamic, dynamic>(method, arguments) ??
        const {},
  );

  static Future<VirtualScreenState> getState() => _state('getState');

  static Future<VirtualScreenState> setEnabled(bool enabled) =>
      _state('setEnabled', {'enabled': enabled});

  static Future<VirtualScreenState> takeControl() => _state('takeControl');

  static Future<VirtualScreenState> handBack() => _state('handBack');

  static Future<VirtualScreenState> stop() => _state('stop');

  /// [packageNames] is the editable part; locked entries always stay blocked.
  static Future<VirtualScreenState> setBlocked(List<String> packageNames) =>
      _state('setBlocked', {'packageNames': packageNames});

  static Future<VirtualScreenCapture> capture({required int maxSide}) async {
    final map = await channel.invokeMapMethod<dynamic, dynamic>('capture', {
      'maxSide': maxSide,
    });
    final jpeg = map?['jpeg'];
    if (jpeg is! Uint8List || jpeg.isEmpty) {
      throw const FormatException('The capture has no picture');
    }
    return VirtualScreenCapture(
      jpeg: jpeg,
      width: _integer(map?['width']),
      height: _integer(map?['height']),
    );
  }

  static Future<void> userTap(int x, int y, {required bool long}) =>
      channel.invokeMethod<void>('userTap', {'x': x, 'y': y, 'long': long});

  static Future<void> userSwipe({
    required int fromX,
    required int fromY,
    required int toX,
    required int toY,
    required int durationMs,
  }) => channel.invokeMethod<void>('userSwipe', {
    'fromX': fromX,
    'fromY': fromY,
    'toX': toX,
    'toY': toY,
    'durationMs': durationMs,
  });

  static Future<void> userText(String text) =>
      channel.invokeMethod<void>('userText', {'text': text});

  static Future<void> userKey(VirtualScreenKey key) =>
      channel.invokeMethod<void>('userKey', {'key': key.wireName});

  /// Launchable apps for the blocked list.
  static Future<List<VirtualScreenApp>> listApps() async =>
      VirtualScreenApp.listFrom(
        await channel.invokeListMethod<dynamic>('listApps'),
      );
}

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

int _integer(Object? value) => value is num ? value.toInt() : 0;
