import 'package:denge/data/app_state.dart';
import 'package:denge/router.dart';
import 'package:denge/screens/setup/setup_goal_screen.dart';
import 'package:denge/screens/setup/setup_result_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final state = AppState.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await state.load();
    state
      ..draft = (SetupDraft()
        ..name = 'Ayşe Yılmaz'
        ..weightKg = 70)
      ..clock = (() => DateTime(2026, 10, 25, 12));
  });

  Future<void> pumpGoal(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const SetupGoalScreen(),
        routes: {AppRoutes.setupResult: (_) => const SetupResultScreen()},
      ),
    );
  }

  testWidgets('switching goal resets a target from the opposite direction', (
    tester,
  ) async {
    await pumpGoal(tester);
    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kiloyu elle gir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '60');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('60 kg'), findsOneWidget);

    await tester.tap(find.text('Kilo almak'));
    await tester.pump();
    expect(find.text('75 kg'), findsOneWidget);

    await tester.tap(find.text('Planımı hesapla'));
    await tester.pumpAndSettle();
    expect(state.weightGoal, WeightGoal.gain);
    expect(state.user.goalWeightKg, 75);
    expect(find.textContaining('kg alarak'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_goal_type'), 'gain');
    expect(prefs.getDouble('user_goal_weight'), 75);
  });

  testWidgets('maintaining weight has no weekly pace or weight change', (
    tester,
  ) async {
    await pumpGoal(tester);
    await tester.tap(find.text('Kilomu korumak'));
    await tester.pump();
    expect(find.text('Haftalık tempo'), findsNothing);
    expect(find.text('70 kg'), findsOneWidget);

    await tester.tap(find.text('Planımı hesapla'));
    await tester.pumpAndSettle();
    expect(state.weightGoal, WeightGoal.maintain);
    expect(state.user.goalWeightKg, 70);
    expect(state.weeklyPaceKg, 0);
    expect(find.textContaining('mevcut kilonu korumana'), findsOneWidget);
    expect(find.textContaining('kg vererek'), findsNothing);
  });
}
