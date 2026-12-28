import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/cards/agent_tool_summary_card.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/cards/bot_status.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/thinking_dots_indicator.dart';

void main() {
  final cases = <String, Widget>{
    'capsule tool card': const AgentToolSummaryCard(
      cardData: {
        'status': 'running',
        'toolTitle': 'Check repo',
        'toolType': 'terminal',
      },
    ),
    'inline tool title': AgentToolSummaryCard(
      cardData: {
        'type': 'agent_tool_summary',
        'status': 'running',
        'toolTitle': 'Read README.md',
        'toolType': 'workspace',
        'rawResultJson': jsonEncode({'type': 'function_call'}),
      },
    ),
    'inline file title': AgentToolSummaryCard(
      cardData: {
        'type': 'agent_tool_summary',
        'status': 'running',
        'toolName': 'file_write',
        'toolType': 'file',
        'filePath': 'notes/draft.md',
        'argsJson': jsonEncode({'path': 'notes/draft.md'}),
        'rawResultJson': jsonEncode({'type': 'function_call'}),
      },
    ),
    'status label': const BotStatus(
      status: BotStatusType.hint,
      hintText: 'Thinking',
      showAvatar: false,
      shimmerText: true,
    ),
    'thinking dots': const ThinkingDotsIndicator(),
  };

  for (final MapEntry(key: name, value: indicator) in cases.entries) {
    testWidgets('$name ticks do not repaint the surrounding message', (
      tester,
    ) async {
      var surroundingPaints = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomPaint(
              painter: _PaintCounter(() => surroundingPaints++),
              child: indicator,
            ),
          ),
        ),
      );
      if (indicator is! ThinkingDotsIndicator) {
        expect(find.byType(ShaderMask), findsOneWidget);
      }
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 16));

      final settledPaints = surroundingPaints;
      expect(settledPaints, greaterThan(0));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(surroundingPaints, settledPaints);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

class _PaintCounter extends CustomPainter {
  const _PaintCounter(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_PaintCounter oldDelegate) => false;
}
