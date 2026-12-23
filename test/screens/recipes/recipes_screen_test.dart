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

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: AppState.forTesting(),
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
}
