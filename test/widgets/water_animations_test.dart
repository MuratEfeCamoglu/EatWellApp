import 'dart:ui' as ui;

import 'package:denge/theme/app_theme.dart';
import 'package:denge/widgets/water_animations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> captureWater(WidgetTester tester, Key key) async {
  return (await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    final frame = await boundary.toImage(pixelRatio: 1);
    try {
      final data = (await frame.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return Uint8List.fromList(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } finally {
      frame.dispose();
    }
  }))!;
}

void main() {
  Future<void> pumpWater(
    WidgetTester tester,
    Key key,
    double progress, {
    bool animate = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 280,
                height: 48,
                child: WaterWaveBar(
                  progress: progress,
                  label: '%${(progress * 100).round()}',
                  animate: animate,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1000));
  }

  for (final progress in [0.0, 1.0, 1.25]) {
    testWidgets('water pixels animate at progress $progress when filled', (
      tester,
    ) async {
      const key = ValueKey('water-frames');
      await pumpWater(tester, key, progress);
      final first = await captureWater(tester, key);
      await tester.pump(const Duration(milliseconds: 400));
      final second = await captureWater(tester, key);
      expect(listEquals(first, second), progress == 0);
      expect(find.text('%${(progress * 100).round()}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('reduced motion keeps a full water surface still', (
    tester,
  ) async {
    const key = ValueKey('still-water');
    await pumpWater(tester, key, 1.25, animate: false);
    final first = await captureWater(tester, key);
    await tester.pump(const Duration(milliseconds: 400));
    final second = await captureWater(tester, key);
    expect(listEquals(first, second), isTrue);
    expect(find.text('%125'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
