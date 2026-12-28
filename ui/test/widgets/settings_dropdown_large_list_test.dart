import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/widgets/omni_menu.dart';
import 'package:ui/widgets/settings_ui.dart';

void main() {
  testWidgets('a searchable selector builds only the visible rows', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: OmniSettingsDropdown<String>(
            dropdownKey: const Key('selector'),
            value: 'model-0',
            selectedLabel: 'model-0',
            searchHint: 'Search',
            options: [
              for (var i = 0; i < 10000; i++)
                OmniSettingsOption(value: 'model-$i', label: 'model-$i'),
            ],
            onChanged: (value) => picked = value,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('selector')));
    await tester.pumpAndSettle();
    expect(find.byType(OmniMenuItem), findsAtLeastNWidgets(3));
    expect(tester.widgetList(find.byType(OmniMenuItem)).length, lessThan(60));

    await tester.enterText(find.byType(TextField), 'model-9999');
    await tester.pumpAndSettle();
    expect(find.byType(OmniMenuItem), findsOneWidget);
    await tester.tap(find.byType(OmniMenuItem));
    await tester.pumpAndSettle();
    expect(picked, 'model-9999');
  });
}
