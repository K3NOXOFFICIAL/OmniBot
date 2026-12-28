import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/chat/widgets/queued_prompt_send_button.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/theme/app_theme.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool steers,
    required bool stops,
    required VoidCallback onPressed,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: QueuedPromptSendButton(
          steers: steers,
          stops: stops,
          onPressed: onPressed,
        ),
      ),
    ),
  );

  testWidgets('names steering, stopping and plain sending', (tester) async {
    var taps = 0;
    await pump(tester, steers: true, stops: true, onPressed: () => taps++);
    await tester.tap(find.text('Steer'));
    expect(taps, 1);

    await pump(tester, steers: false, stops: true, onPressed: () => taps++);
    expect(find.text('Steer'), findsNothing);
    await tester.tap(find.byTooltip('Stop and send now'));
    expect(taps, 2);

    await pump(tester, steers: false, stops: false, onPressed: () => taps++);
    expect(find.byTooltip('Send now'), findsOneWidget);
  });
}
