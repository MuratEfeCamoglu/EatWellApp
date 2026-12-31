import 'package:denge/data/app_state.dart';
import 'package:denge/screens/recipes/recipes_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Every live backdrop filter is blurred again on each scrolled frame; two of
  // them on the featured cards were enough to drop below 60 fps on a phone.
  testWidgets('recipe cards do not blur their backdrop', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    // The featured cards only appear when recipes fit the calorie goal.
    final state = AppState.forTesting()..clock = () => DateTime(2026, 12, 27);
    addTearDown(state.dispose);
    await state.load();
    state.user = state.user.copyWith(calorieGoal: 2000);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const RecipesScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Sana özel'), findsOneWidget);
    final filters = tester.widgetList<BackdropFilter>(
      find.byType(BackdropFilter),
    );
    expect(filters.where((filter) => filter.enabled), isEmpty);
  });

  testWidgets('calorie recommendations only appear when recipes fit', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState.forTesting()..clock = () => DateTime(2026, 12, 27);
    addTearDown(state.dispose);
    await state.load();
    Future<void> showRecipes(int goal) async {
      state.user = state.user.copyWith(calorieGoal: goal);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: RecipesScreen(key: ValueKey(goal)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final goal in [0, 1]) {
      await showRecipes(goal);
      expect(find.text('Sana özel'), findsNothing);
      expect(find.text('Tüm tarifler'), findsOneWidget);
    }
    await showRecipes(2000);
    expect(find.text('Sana özel'), findsOneWidget);
  });
}
