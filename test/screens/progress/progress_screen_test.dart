import 'package:denge/data/app_state.dart';
import 'package:denge/data/db/app_database.dart';
import 'package:denge/screens/progress/progress_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('one weight produces distinct axis labels', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState.forTesting()..clock = () => DateTime(2026, 12, 27);
    addTearDown(state.dispose);
    await state.load();
    await state.logWeight(70);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const ProgressScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final labels = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(LineChart),
            matching: find.byType(Text),
          ),
        )
        .map((widget) => widget.data)
        .whereType<String>()
        .where((text) => RegExp(r'^\d+(,\d+)?$').hasMatch(text))
        .toList();
    expect(labels, containsAll(['69,3', '70,0', '70,7']));
    expect(labels, hasLength(labels.toSet().length));
  });

  testWidgets('chart plots the last weight of each of several days', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var now = DateTime(2026, 10, 5, 8);
    final state = AppState.forTesting()..clock = () => now;
    await tester.runAsync(() async {
      await state.load();
      await state.logWeight(72);
      now = DateTime(2026, 10, 6, 8);
      await state.logWeight(71.6);
      now = DateTime(2026, 10, 7, 8);
      await state.logWeight(71.4);
      now = DateTime(2026, 10, 7, 21);
      await state.logWeight(71.2); // same day: replaces 71.4 on the chart
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProgressScreen(),
        ),
      ),
    );
    await tester.pump();

    final chart = tester.widget<LineChart>(find.byType(LineChart));
    final spots = chart.data.lineBarsData.single.spots;
    expect(spots.map((s) => s.y), [72, 71.6, 71.2]);
  });

  testWidgets('starting weight is the first measurement of the first day', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    var now = DateTime(2026, 10, 5, 8);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final state = AppState.forTesting()..clock = () => now;
    await tester.runAsync(() async {
      await state.load(db: db);
      await state.logWeight(72);
      now = DateTime(2026, 10, 5, 21);
      await state.logWeight(71.4);
    });
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProgressScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(state.weightHistory, hasLength(2));
    expect(find.text('72,0 kg'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
}
