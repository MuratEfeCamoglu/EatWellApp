import 'package:denge/data/app_state.dart';
import 'package:denge/data/mock_data.dart';
import 'package:denge/data/models.dart';
import 'package:denge/screens/home/home_screen.dart';
import 'package:denge/screens/main_shell.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState.forTesting()..clock = (() => DateTime(2026, 10, 21, 12));
    await state.load();
  });

  Future<void> pumpHome(WidgetTester tester, Widget home) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(theme: AppTheme.light(), home: home),
      ),
    );
  }

  testWidgets('week markers follow actual diary entries', (tester) async {
    await pumpHome(tester, const HomeScreen());
    await tester.ensureVisible(find.text('0 günlük seri!'));
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == '21 Ekim: bugün, kayıt yok',
      ),
      findsOneWidget,
    );

    await state.addFoodToMeal(
      MealType.breakfast,
      MockData.searchResults.first,
      1,
    );
    await tester.pump();

    expect(find.text('1 günlük seri!'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == '21 Ekim: kayıt var',
      ),
      findsOneWidget,
    );
  });

  testWidgets('diary shortcut selects the diary tab', (tester) async {
    await pumpHome(tester, const MainShell());
    await tester.ensureVisible(find.text('Günlüğe git'));
    await tester.tap(find.text('Günlüğe git'));
    await tester.pump();

    expect(
      tester
          .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
          .currentIndex,
      1,
    );
  });

  testWidgets('avatar and streak shortcuts open their tabs', (tester) async {
    await pumpHome(tester, const MainShell());
    await tester.tap(find.byType(CircleAvatar).first);
    await tester.pump();
    expect(
      tester
          .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
          .currentIndex,
      4,
    );

    await tester.tap(find.text('Ana Sayfa').last);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.local_fire_department_rounded).first);
    await tester.pump();
    expect(
      tester
          .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
          .currentIndex,
      2,
    );
  });
}
