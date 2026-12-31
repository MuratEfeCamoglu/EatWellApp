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

  testWidgets('unverified catalog nutrition is marked in search and portion', (
    tester,
  ) async {
    await pump(tester, dark: true, textScale: 1.35, size: const Size(360, 800));
    final query = find.byType(TextField);
    final estimate = find.textContaining('· Tahmini', findRichText: true);

    await tester.enterText(query, 'Izgara Tavuk Göğsü');
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: results, matching: find.text('Izgara Tavuk Göğsü')),
      findsOneWidget,
    );
    expect(estimate, findsNothing);

    await tester.enterText(query, 'Mercimek Çorbası');
    await tester.pumpAndSettle();
    expect(estimate, findsOneWidget);
    await tester.tap(
      find.descendant(of: results, matching: find.text('Mercimek Çorbası')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Tahmini toplam'), findsOneWidget);
    expect(state.todayEntries, isEmpty);
    expect(tester.takeException(), isNull);
  });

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
    'scrolling results leaves the create action fixed above the list',
    (tester) async {
      await pump(tester);
      final actionRect = tester.getRect(create);
      await tester.drag(results, const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(tester.getRect(create), actionRect);
      expect(
        tester.getRect(results).top,
        greaterThanOrEqualTo(actionRect.bottom),
      );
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

  testWidgets('meal switch, quick add, undo, live tray and quantity changes', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Öğle yemeğine ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kahvaltı'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'menemen');
    await tester.pumpAndSettle();
    final add = find.byTooltip('Menemen ekle');
    for (var i = 0; i < 3; i++) {
      await tester.tap(add);
      await tester.pumpAndSettle();
    }
    expect(state.todayEntries.length, 3);
    expect(
      state.todayEntries.every((e) => e.meal == MealType.breakfast),
      isTrue,
    );
    expect(find.text('Menemen ×3'), findsOneWidget);
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(state.todayEntries.length, 2);
    await tester.drag(
      find.byKey(const ValueKey('meal-tray')),
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
    expect(find.text('×2'), findsOneWidget);
    await tester.tap(find.byTooltip('Menemen artır'));
    await tester.pumpAndSettle();
    expect(find.text('×3'), findsOneWidget);
    await tester.tap(find.byTooltip('Menemen azalt'));
    await tester.pumpAndSettle();
    expect(find.text('×2'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kahvaltıya ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Akşam yemeği'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('meal-tray')), findsNothing);
    expect(find.text('Akşam yemeğine ekle'), findsOneWidget);
  });
  testWidgets(
    'first photo tap explains what to photograph without opening camera',
    (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('Fotoğrafla tanı'));
      await tester.pumpAndSettle();
      expect(find.text('Fotoğraf çek'), findsOneWidget);
      expect(state.todayEntries, isEmpty);
    },
  );

  testWidgets(
    'tray and recipe action stay usable above keyboard after adding food',
    (tester) async {
      await pump(
        tester,
        keyboard: true,
        textScale: 1.6,
        size: const Size(320, 640),
      );
      await state.addFoodToMeal(
        MealType.lunch,
        const FoodItem(
          name: 'Pilav',
          brand: 'Ev',
          servingLabel: '1 porsiyon',
          caloriesPer100g: 120,
          proteinG: 2,
          carbsG: 20,
          fatG: 3,
        ),
        1,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('meal-tray')).hitTestable(),
        findsOneWidget,
      );
      expect(create.hitTestable(), findsOneWidget);
      expect(tester.getSize(results).height, greaterThan(40));
    },
  );
}
