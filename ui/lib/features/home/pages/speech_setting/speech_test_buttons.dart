import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/voice_playback_channel_service.dart';
import 'package:ui/services/voice_playback_coordinator.dart';
import 'package:ui/theme/theme_context.dart';

enum SpeechTest { dictation, readAloud }

enum SpeechTestStatus {
  listening,
  transcribing,
  heard,
  nothingHeard,
  permissionNeeded,
  failed,
}

/// [text] is the recognised text or the error text as it came.
typedef SpeechTestResult = ({SpeechTestStatus status, String text});

class _Run {
  _Run(this.test);

  static int _nextId = 0;

  final SpeechTest test;
  final String id =
      'speech-test-${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';
  Timer? limit;
  bool recording = false;

  /// The player refused the sample. Its reason can still follow as an event.
  bool refused = false;
}

/// Runs one test at a time with the saved speech settings.
class SpeechTestController extends ChangeNotifier {
  static const listenTime = Duration(seconds: 3);
  static const _speechInput = MethodChannel('cn.com.omnimind.bot/SpeechInput');

  final _results = <SpeechTest, SpeechTestResult>{};
  _Run? _run;
  StreamSubscription<VoicePlaybackEvent>? _playback;

  SpeechTest? get running => _run?.test;

  SpeechTestResult? resultOf(SpeechTest test) => _results[test];

  Future<void> testReadAloud(String sample) async {
    if (_run != null) return;
    final run = _begin(SpeechTest.readAloud);
    _playback = VoicePlaybackChannelService.events
        .where((event) => event.messageId == run.id)
        .listen((event) => _onPlayback(run, event));
    final accepted = await VoicePlaybackChannelService.speakText(
      messageId: run.id,
      text: sample,
    );
    if (accepted || !_isCurrent(run)) return;
    run.refused = true;
    _end(run, SpeechTestStatus.failed);
  }

  void _onPlayback(_Run run, VoicePlaybackEvent event) {
    if (!_isCurrent(run) && !run.refused) return;
    switch (event.status) {
      case VoicePlaybackStatus.error:
        _end(run, SpeechTestStatus.failed, event.error);
      case VoicePlaybackStatus.completed || VoicePlaybackStatus.idle:
        if (_isCurrent(run)) _end(run);
      case VoicePlaybackStatus.synthesizing ||
          VoicePlaybackStatus.playing ||
          VoicePlaybackStatus.paused:
        break;
    }
  }

  Future<void> testDictation() async {
    if (_run != null) return;
    final run = _begin(SpeechTest.dictation);
    try {
      final allowed = await _allowed();
      if (!_isCurrent(run)) return;
      if (!allowed) return _end(run, SpeechTestStatus.permissionNeeded);
      await VoicePlaybackCoordinator.instance.beginSpeechInput(run);
      if (!_isCurrent(run)) return;
      run.recording = true;
      _show(run, SpeechTestStatus.listening);
      run.limit = Timer(listenTime, () => unawaited(_finish(run)));
      final text = await _speechInput.invokeMethod<String>('start', {
        'id': run.id,
      });
      if (!_isCurrent(run)) return;
      final heard = text?.trim() ?? '';
      _end(
        run,
        heard.isEmpty ? SpeechTestStatus.nothingHeard : SpeechTestStatus.heard,
        heard,
      );
    } on PlatformException catch (error) {
      _fail(run, error);
    }
  }

  Future<bool> _allowed() async {
    var status = await _speechInput.invokeMethod<String>('permissionStatus');
    if (status == 'settings') {
      await _speechInput.invokeMethod<void>('openPermissionSettings');
    } else if (status != 'granted') {
      status = await _speechInput.invokeMethod<String>('requestPermission');
    }
    return status == 'granted';
  }

  /// Ends the recording. The text comes back from `start`.
  Future<void> _finish(_Run run) async {
    if (!_isCurrent(run)) return;
    _show(run, SpeechTestStatus.transcribing);
    try {
      await _speechInput.invokeMethod<Object?>('finish', {'id': run.id});
    } on PlatformException catch (error) {
      _fail(run, error);
    }
  }

  void _fail(_Run run, PlatformException error) {
    if (!_isCurrent(run)) return;
    if (run.recording) unawaited(_cancelRecording(run));
    if (error.code == 'no_speech') {
      _end(run, SpeechTestStatus.nothingHeard);
    } else {
      _end(run, SpeechTestStatus.failed, error.message ?? error.code);
    }
  }

  Future<void> _cancelRecording(_Run run) async {
    try {
      await _speechInput.invokeMethod<Object?>('cancel', {'id': run.id});
    } on PlatformException catch (error) {
      debugPrint('Speech test cancel failed: ${error.code}');
    }
  }

  /// Stops the running test without a result.
  void stop() {
    final run = _run;
    if (run == null) return;
    if (run.test == SpeechTest.readAloud) {
      unawaited(VoicePlaybackChannelService.stopPlayback(run.id));
    } else if (run.recording) {
      unawaited(_cancelRecording(run));
    }
    _end(run);
  }

  /// Old results say nothing about changed settings.
  void reset() {
    stop();
    _forgetPlayback();
    _results.clear();
    notifyListeners();
  }

  bool _isCurrent(_Run run) => identical(_run, run);

  _Run _begin(SpeechTest test) {
    _forgetPlayback();
    _results.remove(test);
    final run = _run = _Run(test);
    notifyListeners();
    return run;
  }

  void _show(_Run run, SpeechTestStatus status, [String text = '']) {
    _results[run.test] = (status: status, text: text);
    notifyListeners();
  }

  void _end(_Run run, [SpeechTestStatus? status, String text = '']) {
    run.limit?.cancel();
    VoicePlaybackCoordinator.instance.endSpeechInput(run);
    if (!run.refused) _forgetPlayback();
    _run = null;
    _results.remove(run.test);
    if (status != null) _results[run.test] = (status: status, text: text);
    notifyListeners();
  }

  void _forgetPlayback() {
    unawaited(_playback?.cancel());
    _playback = null;
  }

  @override
  void dispose() {
    stop();
    _forgetPlayback();
    super.dispose();
  }
}

/// Starts or stops one [test] and shows its result.
class SpeechTestButton extends StatelessWidget {
  const SpeechTestButton({
    super.key,
    required this.controller,
    required this.test,
    required this.enabled,
  });

  final SpeechTestController controller;
  final SpeechTest test;

  /// Whether the saved settings are complete and nothing is being saved.
  final bool enabled;

  String _resultText(BuildContext context, SpeechTestResult result) {
    final l10n = context.l10n;
    return switch (result.status) {
      SpeechTestStatus.listening => l10n.speechTestListening(
        SpeechTestController.listenTime.inSeconds,
      ),
      SpeechTestStatus.transcribing => l10n.speechTestTranscribing,
      SpeechTestStatus.heard => result.text,
      SpeechTestStatus.nothingHeard => l10n.speechTestNothingHeard,
      SpeechTestStatus.permissionNeeded => l10n.speechTestPermission,
      SpeechTestStatus.failed =>
        result.text.trim().isEmpty ? l10n.speechTestFailed : result.text,
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final l10n = context.l10n;
      final palette = context.omniPalette;
      final running = controller.running;
      final result = controller.resultOf(test);
      final VoidCallback? onPressed;
      if (running == test) {
        onPressed = controller.stop;
      } else if (!enabled || running != null) {
        onPressed = null;
      } else if (test == SpeechTest.dictation) {
        onPressed = () => unawaited(controller.testDictation());
      } else {
        onPressed = () =>
            unawaited(controller.testReadAloud(l10n.speechTestSample));
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              key: Key('speech-test-${test.name}'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: onPressed,
              icon: Icon(
                running == test ? LucideIcons.square : LucideIcons.play,
                size: 18,
              ),
              label: Text(
                running == test
                    ? l10n.speechTestStop
                    : test == SpeechTest.dictation
                    ? l10n.speechTestDictation
                    : l10n.speechTestReadAloud,
              ),
            ),
            if (result != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Semantics(
                  // Without its own node the whole group is read again.
                  container: true,
                  liveRegion: true,
                  child: Text(
                    _resultText(context, result),
                    key: Key('speech-test-${test.name}-result'),
                    style: TextStyle(
                      color: result.status == SpeechTestStatus.failed
                          ? Theme.of(context).colorScheme.error
                          : palette.textSecondary,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
