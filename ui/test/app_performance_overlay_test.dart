import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/app_bootstrap.dart';
import 'package:ui/services/performance_overlay_service.dart';
import 'package:ui/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the performance overlay follows its session switch', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    addTearDown(() => performanceOverlayNotifier.value = false);
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pump();
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));

    expect(app().showPerformanceOverlay, isFalse);
    performanceOverlayNotifier.value = true;
    await tester.pump();
    expect(app().showPerformanceOverlay, isTrue);
    performanceOverlayNotifier.value = false;
    await tester.pump();
    expect(app().showPerformanceOverlay, isFalse);
  });
}
