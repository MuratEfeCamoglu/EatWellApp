import 'package:denge/data/app_state.dart';
import 'package:denge/data/models.dart';
import 'package:denge/screens/food/food_detail_screen.dart';
import 'package:denge/screens/search/search_screen.dart';
import 'package:denge/screens/recipes/recipe_recommendation_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppState state;
  final create = find.byKey(const ValueKey('find-recipes-from-ingredients'));
  final results = find.byKey(const ValueKey('food-search-results'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    state = AppState.forTesting()..clock = () => DateTime(2026, 12, 1, 12);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool dark = false,
    bool keyboard = false,
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..viewInsets = FakeViewPadding(bottom: keyboard ? 280 : 0);
    addTearDown(tester.view.reset);
    await state.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const SearchScreen(initialMeal: MealType.lunch),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(TextFormField),
  );

  testWidgets('create action opens without searching and writes nothing', (
    tester,
  ) async {
    await pump(tester);
    expect(create.hitTestable(), findsOneWidget);
    await tester.tap(create);
    await tester.pumpAndSettle();

    final form = tester.widget<RecipeRecommendationScreen>(
      find.byType(RecipeRecommendationScreen),
    );
    expect(form.initialQuery, isEmpty);
    expect(form.initialMeal, MealType.lunch);
    expect(state.customFoods, isEmpty);
    expect(state.todayEntries, isEmpty);
  });

  testWidgets(
    'create action keeps matching query and meal without adding food',
    (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), '  pilav  ');
      await tester.pumpAndSettle();
      expect(results, findsOneWidget);
      await tester.tap(create);
      await tester.pumpAndSettle();

      final form = tester.widget<RecipeRecommendationScreen>(
        find.byType(RecipeRecommendationScreen),
      );
      expect(form.initialQuery, 'pilav');
      expect(form.initialMeal, MealType.lunch);
      Navigator.of(
        tester.element(find.byType(RecipeRecommendationScreen)),
      ).pop();
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '  pilav  ',
      );
      expect(state.customFoods, isEmpty);
      expect(state.todayEntries, isEmpty);
    },
  );

  testWidgets(
    'created food is listed and logged only after meal confirmation',
    (tester) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'Ev öğünüm');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Yiyeceği kendin ekle'));
      await tester.tap(find.text('Yiyeceği kendin ekle'));
      await tester.pumpAndSettle();
      await tester.enterText(field('Ad'), 'Ev öğünüm');
      await tester.enterText(field('Kalori'), '240');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.byType(FoodDetailScreen), findsOneWidget);
      expect(state.customFoods.single.name, 'Ev öğünüm');
      expect(state.todayEntries, isEmpty);
      await tester.tap(find.textContaining('Öğle yemeğine ekle'));
      await tester.pumpAndSettle();
      expect(state.todayEntries.single.meal, MealType.lunch);
      expect(state.todayEntries.single.source, FoodLogSource.custom);
      expect(state.todayEntries.single.sourceRef, state.customFoods.single.id);
      expect(find.text('Kendi yiyeceklerin'), findsOneWidget);
      expect(
        find.descendant(of: results, matching: find.text('Ev öğünüm')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'scrolling results leaves the create action fixed below the list',
    (tester) async {
      await pump(tester);
      final actionRect = tester.getRect(create);
      await tester.drag(results, const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(tester.getRect(create), actionRect);
      expect(tester.getRect(results).bottom, lessThanOrEqualTo(actionRect.top));
      expect(create.hitTestable(), findsOneWidget);
    },
  );

  for (final dark in [false, true]) {
    for (final keyboard in [false, true]) {
      testWidgets('create stays reachable with large text ($dark, $keyboard)', (
        tester,
      ) async {
        await pump(
          tester,
          dark: dark,
          keyboard: keyboard,
          textScale: 1.6,
          size: const Size(320, 640),
        );
        expect(tester.takeException(), isNull);
        expect(create.hitTestable(), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'olmayan bir yiyecek');
        await tester.pumpAndSettle();
        expect(find.text('Sonuç bulunamadı'), findsOneWidget);
        expect(create.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
