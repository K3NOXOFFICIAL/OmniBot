import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_action.dart';
import 'package:ui/features/home/pages/virtual_screen/blocked_app_picker.dart';
import 'package:ui/features/home/pages/virtual_screen/virtual_screen_picture.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/virtual_screen_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/flclash/page_activity.dart';
import 'package:ui/widgets/omni_adaptive_layout.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:ui/widgets/settings_section_title.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Shows the private display of the agents and lets the user take over.
/// The contract is docs/VSCREEN.md.
class VirtualScreenPage extends StatefulWidget {
  const VirtualScreenPage({super.key});

  static const pollInterval = Duration(milliseconds: 500);

  /// Longest side of the live picture in pixels.
  static const captureMaxSide = 960;

  @override
  State<VirtualScreenPage> createState() => _VirtualScreenPageState();
}

class _VirtualScreenPageState extends State<VirtualScreenPage>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  late final StreamSubscription<VirtualScreenState> _changes;
  Timer? _pollTimer;
  bool _visible = false;
  bool _active = false;
  bool _capturing = false;
  bool _busy = false;
  VirtualScreenState? _state;
  Object? _loadError;

  /// Counts state changes, so that a slow read cannot replace a newer state.
  int _stateVersion = 0;

  MemoryImage? _picture;
  Size _pictureSize = Size.zero;
  Object? _captureError;

  bool get _captureBlocked => switch (_captureError) {
    PlatformException(:final code) =>
      code == VirtualScreenService.blockedAppCode,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changes = VirtualScreenService.changes.listen(_apply);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tickers are off below an opaque route.
    _visible =
        TickerMode.valuesOf(context).enabled &&
        FlClashPageActivityScope.isActiveOf(context);
    _updateActive(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      setState(() => _updateActive(state));

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_changes.cancel());
    _pollTimer?.cancel();
    _dropPicture();
    _text.dispose();
    super.dispose();
  }

  void _updateActive(AppLifecycleState? lifecycle) {
    final resumed = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    final active = _visible && resumed;
    if (active == _active) return;
    _active = active;
    if (active) unawaited(_refresh());
    _updatePolling();
  }

  /// Runs only while the page is in front and the display is open.
  void _updatePolling() {
    if (!_active || _state?.open != true) {
      _pollTimer?.cancel();
      _pollTimer = null;
      _dropPicture();
      _captureError = null;
      return;
    }
    if (_pollTimer != null) return;
    unawaited(_capture());
    _pollTimer = Timer.periodic(
      VirtualScreenPage.pollInterval,
      (_) => unawaited(_capture()),
    );
  }

  /// Also takes the picture out of the image cache.
  void _dropPicture() {
    final picture = _picture;
    _picture = null;
    if (picture != null) unawaited(picture.evict());
  }

  void _apply(VirtualScreenState state) {
    if (!mounted) return;
    setState(() {
      _stateVersion++;
      _state = state;
      _loadError = null;
      if (state.foregroundBlocked) _dropPicture();
      _updatePolling();
    });
  }

  Future<void> _refresh() async {
    final version = _stateVersion;
    try {
      final state = await VirtualScreenService.getState();
      if (version == _stateVersion) _apply(state);
    } catch (error) {
      debugPrint('Virtual screen state failed: $error');
      if (mounted && version == _stateVersion) {
        setState(() => _loadError = error);
      }
    }
  }

  Future<void> _capture() async {
    if (_capturing) return;
    _capturing = true;
    VirtualScreenCapture? capture;
    Object? failure;
    try {
      capture = await VirtualScreenService.capture(
        maxSide: VirtualScreenPage.captureMaxSide,
      );
    } catch (error) {
      failure = error;
    } finally {
      _capturing = false;
    }
    if (!mounted || _pollTimer == null) return;
    // The state tells what is in front; read it again when the two disagree.
    if (failure != null && _captureError == null ||
        failure == null && _state!.foregroundBlocked) {
      unawaited(_refresh());
    }
    setState(() {
      _dropPicture();
      _captureError = failure;
      if (capture == null || _state!.foregroundBlocked) return;
      _picture = MemoryImage(capture.jpeg);
      _pictureSize = capture.width > 0 && capture.height > 0
          ? Size(capture.width.toDouble(), capture.height.toDouble())
          : _displaySize;
    });
  }

  Size get _displaySize =>
      Size(_state!.width.toDouble(), _state!.height.toDouble());

  String _errorText(Object error) {
    if (error is! PlatformException) return context.l10n.vscreenActionFailed;
    if (error.code == VirtualScreenService.blockedAppCode) {
      return context.l10n.vscreenBlockedTitle;
    }
    return error.message ?? context.l10n.vscreenActionFailed;
  }

  void _showError(Object error) {
    if (mounted) showToast(_errorText(error), type: ToastType.error);
  }

  Future<void> _change(Future<VirtualScreenState> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _apply(await action());
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Returns whether the display took the input.
  Future<bool> _send(Future<void> Function() input) async {
    try {
      await input();
      return true;
    } catch (error) {
      _showError(error);
      return false;
    }
  }

  Future<void> _sendText() async {
    final text = _text.text;
    if (text.isEmpty) return;
    final sent = await _send(() => VirtualScreenService.userText(text));
    if (sent && mounted && _text.text == text) _text.clear();
  }

  List<String> get _editableBlocked => [
    for (final app in _state!.blocked)
      if (!app.locked) app.packageName,
  ];

  Future<void> _addBlocked() async {
    final app = await pickAppToBlock(
      context,
      blocked: {for (final app in _state!.blocked) app.packageName},
    );
    if (app == null || !mounted) return;
    await _change(
      () => VirtualScreenService.setBlocked([
        ..._editableBlocked,
        app.packageName,
      ]),
    );
  }

  Future<void> _removeBlocked(VirtualScreenApp app) async {
    final l10n = context.l10n;
    final confirmed = await AppDialog.confirm(
      context,
      title: l10n.vscreenUnblockTitle(app.label),
      content: l10n.vscreenUnblockDesc,
      cancelText: context.trLegacy('取消'),
      confirmText: l10n.vscreenUnblock,
    );
    if (confirmed != true || !mounted) return;
    await _change(
      () => VirtualScreenService.setBlocked([
        for (final packageName in _editableBlocked)
          if (packageName != app.packageName) packageName,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: context.omniPalette.pageBackground,
      appBar: CommonAppBar(
        title: context.l10n.vscreenTitle,
        primary: true,
        frostedBackdrop: true,
      ),
      body: Builder(
        builder: (bodyContext) => OmniContentWidth(
          child: ListView(
            padding: edgeToEdgeScrollPadding(
              bodyContext,
              const EdgeInsets.fromLTRB(22, 12, 22, 32),
              includeTop: true,
            ),
            children: [
              if (state != null) ...[
                _buildSwitch(state),
                if (!state.available) ...[
                  const SizedBox(height: 14),
                  _buildUnavailable(state),
                ],
                if (state.open) ...[
                  const SizedBox(height: 26),
                  _buildLive(state),
                ],
                const SizedBox(height: 26),
                _buildBlocked(state),
              ] else if (_loadError != null)
                _buildLoadError()
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    bool primary = false,
  }) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: TerminalAction(
      primary: primary,
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    ),
  );

  Widget _note(String text) => Text(
    text,
    style: TextStyle(
      color: context.omniPalette.textSecondary,
      fontSize: 13,
      height: 1.5,
    ),
  );

  Widget _buildSwitch(VirtualScreenState state) => OmniSettingsGroup(
    children: [
      MergeSemantics(
        child: OmniSettingsTile(
          icon: LucideIcons.appWindow,
          title: context.l10n.vscreenTitle,
          subtitle: context.l10n.vscreenSwitchDesc,
          translateText: false,
          trailing: OmniSettingsSwitch(
            value: state.enabled,
            // Turning it off works also while it is unavailable.
            enabled: !_busy && (state.available || state.enabled),
            onToggle: (enabled) =>
                _change(() => VirtualScreenService.setEnabled(enabled)),
          ),
        ),
      ),
    ],
  );

  Widget _buildUnavailable(VirtualScreenState state) => OmniGlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _note(state.availabilityMessage ?? context.l10n.vscreenUnavailable),
        const SizedBox(height: 12),
        _action(
          label: context.l10n.vscreenOpenPermissions,
          icon: LucideIcons.shieldCheck,
          onPressed: () => GoRouterManager.push('/home/authorize_setting'),
        ),
      ],
    ),
  );

  Widget _buildLoadError() => OmniGlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _note(switch (_loadError) {
          PlatformException(:final message?) => message,
          _ => context.l10n.vscreenLoadFailed,
        }),
        const SizedBox(height: 12),
        _action(
          label: context.l10n.vscreenRetry,
          icon: LucideIcons.refreshCw,
          onPressed: _refresh,
        ),
      ],
    ),
  );

  Widget _buildLive(VirtualScreenState state) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    final blocked = state.foregroundBlocked || _captureBlocked;
    final at = state.lastActionAt;
    final lastAction = [
      ?state.lastAction,
      if (at != null)
        MaterialLocalizations.of(context)
            .formatTimeOfDay(TimeOfDay.fromDateTime(at)),
    ].join(' · ');
    return OmniGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            state.foregroundLabel ??
                state.foregroundPackage ??
                l10n.vscreenNoApp,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          if (state.owner case final owner?) _note(l10n.vscreenOwner(owner)),
          if (lastAction.isNotEmpty) _note(l10n.vscreenLastAction(lastAction)),
          if (state.userControl) _note(l10n.vscreenYouControl),
          const SizedBox(height: 12),
          _buildPicture(state, blocked: blocked),
          const SizedBox(height: 12),
          if (state.userControl) ...[
            // Without a picture the user cannot see where the text goes.
            if (!blocked) ...[_buildTextField(), const SizedBox(height: 8)],
            _buildKeys(),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: state.userControl
                    ? _action(
                        label: l10n.vscreenHandBack,
                        icon: LucideIcons.undo2,
                        primary: true,
                        onPressed: _busy
                            ? null
                            : () => _change(VirtualScreenService.handBack),
                      )
                    : _action(
                        label: l10n.vscreenTakeControl,
                        icon: LucideIcons.hand,
                        primary: true,
                        onPressed: _busy
                            ? null
                            : () => _change(VirtualScreenService.takeControl),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _action(
                  label: l10n.vscreenStop,
                  icon: LucideIcons.square,
                  onPressed: _busy
                      ? null
                      : () => _change(VirtualScreenService.stop),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPicture(VirtualScreenState state, {required bool blocked}) {
    final l10n = context.l10n;
    final picture = _picture;
    final display = _displaySize;
    final Widget content;
    if (blocked) {
      content = _placeholder(
        LucideIcons.shieldOff,
        l10n.vscreenBlockedTitle,
        l10n.vscreenBlockedDesc,
      );
    } else if (_captureError case final error?) {
      content = _placeholder(
        LucideIcons.imageOff,
        l10n.vscreenNoPicture,
        _errorText(error),
      );
    } else if (picture == null) {
      content = const Center(child: CircularProgressIndicator());
    } else {
      content = VirtualScreenPicture(
        image: picture,
        pictureSize: _pictureSize,
        displaySize: display,
        interactive: state.userControl,
        semanticLabel: l10n.vscreenPictureLabel(
          state.foregroundLabel ?? l10n.vscreenNoApp,
        ),
        onTap: (x, y, {required long}) =>
            _send(() => VirtualScreenService.userTap(x, y, long: long)),
        onSwipe: (from, to, time) => _send(
          () => VirtualScreenService.userSwipe(
            fromX: from.x,
            fromY: from.y,
            toX: to.x,
            toY: to.y,
            durationMs: time.inMilliseconds.clamp(50, 5000),
          ),
        ),
      );
    }
    // Leaves room beside the picture, so that the page can still be scrolled.
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    return LayoutBuilder(
      builder: (context, constraints) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: display.isEmpty
              ? maxHeight
              : math.min(constraints.maxWidth / display.aspectRatio, maxHeight),
          width: double.infinity,
          color: context.omniPalette.surfaceSecondary,
          child: content,
        ),
      ),
    );
  }

  Widget _placeholder(IconData icon, String title, String text) {
    final palette = context.omniPalette;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, size: 32, color: palette.textTertiary),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (text != title) ...[
              const SizedBox(height: 4),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textSecondary, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTextField() => TextField(
    controller: _text,
    // The text can be private: the keyboard must not learn it.
    autocorrect: false,
    enableSuggestions: false,
    enableIMEPersonalizedLearning: false,
    textInputAction: TextInputAction.send,
    onSubmitted: (_) => _sendText(),
    decoration: omniSettingsInputDecoration(
      context,
      hintText: context.l10n.vscreenTextHint,
      suffixIcon: _iconButton(
        LucideIcons.sendHorizontal,
        context.l10n.vscreenSendText,
        _sendText,
      ),
    ),
  );

  Widget _iconButton(IconData icon, String label, VoidCallback? onPressed) =>
      IconButton(
        tooltip: label,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: Icon(icon, size: 20),
        onPressed: onPressed,
      );

  Widget _buildKeys() {
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final (key, icon, label) in [
          (VirtualScreenKey.back, LucideIcons.arrowLeft, l10n.vscreenKeyBack),
          (
            VirtualScreenKey.recents,
            LucideIcons.layers,
            l10n.vscreenKeyRecents,
          ),
          (VirtualScreenKey.delete, LucideIcons.delete, l10n.vscreenKeyDelete),
          (
            VirtualScreenKey.enter,
            LucideIcons.cornerDownLeft,
            l10n.vscreenKeyEnter,
          ),
        ])
          _iconButton(
            icon,
            label,
            () => _send(() => VirtualScreenService.userKey(key)),
          ),
      ],
    );
  }

  Widget _buildBlocked(VirtualScreenState state) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionTitle(
          label: l10n.vscreenBlockedApps,
          subtitle: l10n.vscreenBlockedAppsDesc,
        ),
        OmniSettingsGroup(
          dividerIndent: 18,
          children: [
            OmniSettingsTile(
              title: l10n.vscreenBlockApp,
              icon: LucideIcons.plus,
              translateText: false,
              showChevron: false,
              onTap: _busy ? null : _addBlocked,
            ),
            for (final app in state.blocked)
              OmniSettingsTile(
                key: ValueKey('vscreen-blocked-${app.packageName}'),
                title: app.label,
                translateText: false,
                padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
                trailing: app.locked
                    ? SizedBox.square(
                        dimension: 48,
                        child: Icon(
                          LucideIcons.lock,
                          size: 18,
                          color: palette.textTertiary,
                          semanticLabel: l10n.vscreenAlwaysBlocked,
                        ),
                      )
                    : _iconButton(
                        LucideIcons.x,
                        l10n.vscreenUnblockApp(app.label),
                        _busy ? null : () => _removeBlocked(app),
                      ),
              ),
          ],
        ),
      ],
    );
  }
}
