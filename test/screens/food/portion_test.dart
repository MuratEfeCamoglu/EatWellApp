import 'package:denge/data/app_state.dart';
import 'package:denge/data/food_measure.dart';
import 'package:denge/data/models.dart';
import 'package:denge/data/product_lookup.dart';
import 'package:denge/data/stats/daily_summary.dart';
import 'package:denge/screens/search/search_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const code = '3017620422003';
FoodItem product({String size = '15 g', String unit = 'g'}) =>
    (parseOpenFoodFactsResponse({
              'status': 1,
              'product': {
                'product_name': 'Nutella',
                'brands': 'Ferrero',
                'serving_size': size,
                'product_quantity_unit': unit,
                'nutriments': {
                  'energy-kcal_100g': 539,
                  'proteins_100g': 6.3,
                  'fat_100g': 30.9,
                  'carbohydrates_100g': 57.5,
                },
              },
            })
            as ProductFound)
        .food;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'label portions and estimated measures preserve the nutrition basis',
    () {
      final food = product();
      expect(food.portionSize, 15);
      final units = measuresFor(food);
      expect(units.first.label, 'g');
      expect(units.firstWhere((u) => u.label == 'porsiyon').perUnit, 0.15);
      expect(
        units.firstWhere((u) => u.label == 'yemek kaşığı').estimate,
        isTrue,
      );
      expect(servingText(food.servingLabel, 0.15), '15 g');
      expect(product(size: '200 ml', unit: 'ml').servingLabel, '100 ml');
      expect(product(size: '200 ml').portionSize, isNull);
      expect(metricOf('1 şişe (250 ml)')?.size, 250);
      expect(metricOf('1 dilim (30 g)')?.size, 30);
      expect(metricOf('1 porsiyon'), isNull);
    },
  );
  test(
    'recent barcodes survive reload, reorder and can be removed without deleting meals',
    () async {
      final state = AppState.forTesting();
      await state.load();
      final food = product();
      for (final id in [code, '12345678', code]) {
        await state.addFoodToMeal(
          MealType.breakfast,
          food,
          0.15,
          source: FoodLogSource.barcode,
          sourceRef: id,
        );
      }
      expect(state.todayEntries.first.kcal, 81);
      await state.updateEntry(state.todayEntries.first.id, amount: 1);
      expect(state.todayEntries.first.kcal, 539);
      expect(groupServings(state.todayEntries).length, 2);
      final reopened = AppState.forTesting();
      await reopened.load();
      expect(reopened.recentProducts.map((r) => r.code), [code, '12345678']);
      expect(reopened.recentProducts.first.food.portionSize, 15);
      await state.removeRecentProduct(code);
      expect(state.todayEntries.length, 3);
      expect(state.recentProducts.single.code, '12345678');
      state.dispose();
      reopened.dispose();
    },
  );

  testWidgets('repeat remembers 12.5 grams and logs to the selected day', (
    tester,
  ) async {
    final state = AppState.forTesting()..clock = () => DateTime(2026, 10, 7, 9);
    await state.load();
    await state.addFoodToMeal(
      MealType.breakfast,
      product(),
      0.125,
      source: FoodLogSource.barcode,
      sourceRef: code,
    );
    final day = DateTime(2026, 10, 5);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: SearchScreen(initialMeal: MealType.dinner, day: day),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-3017620422003')));
    await tester.pumpAndSettle();
    expect(find.text('Akşam yemeğine ekle · 67 kcal'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('repeat-3017620422003')));
    await tester.pumpAndSettle();
    final row = (await state.watchEntriesForDate(day).first).single;
    expect(row.meal, MealType.dinner);
    expect(row.amount, 0.125);
    expect(row.kcal, 67);
    expect(state.todayEntries.single.meal, MealType.breakfast);
    expect(find.textContaining('Nutella · 12,5 g'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('reuse barcode offline and edit grams, dark=$dark', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = AppState.forTesting();
      await state.load();
      await state.addFoodToMeal(
        MealType.breakfast,
        product(),
        1,
        source: FoodLogSource.barcode,
        sourceRef: code,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const SearchScreen(initialMeal: MealType.dinner),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Son eklenenler'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('recent-3017620422003')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15 g'));
      await tester.pumpAndSettle();
      expect(find.text('Akşam yemeğine ekle · 81 kcal'), findsOneWidget);
      await tester.drag(
        find.byKey(const ValueKey('portion-ruler')),
        const Offset(-72, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Akşam yemeğine ekle · 81 kcal'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('enter-amount')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Uygula'));
      await tester.pumpAndSettle();
      expect(find.textContaining('arasında bir değer'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '12,5');
      await tester.tap(find.text('Uygula'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Akşam yemeğine ekle · 67 kcal'));
      await tester.pumpAndSettle();
      expect(state.todayEntries.last.amount, 0.125);
      expect(state.todayEntries.last.sourceRef, code);
      expect(state.todayEntries.last.meal, MealType.dinner);
      expect(find.textContaining('Nutella · 12,5 g'), findsOneWidget);
      await tester.tap(find.byTooltip('Nutella geçmişten kaldır'));
      await tester.pumpAndSettle();
      expect(state.recentProducts, isEmpty);
      expect(state.todayEntries.length, 2);
    });
  }

  testWidgets(
    'heart persists across reload, favorites open independently of recent history',
    (tester) async {
      final state = AppState.forTesting();
      await state.load();
      await state.addFoodToMeal(
        MealType.breakfast,
        product(),
        1,
        source: FoodLogSource.barcode,
        sourceRef: code,
      );
      Future<void> open(AppState owner) async {
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: owner,
            child: MaterialApp(
              key: ObjectKey(owner),
              theme: AppTheme.light(),
              home: const SearchScreen(initialMeal: MealType.lunch),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await open(state);
      await tester.tap(find.byKey(const ValueKey('recent-3017620422003')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Favorilere ekle'));
      await tester.pumpAndSettle();
      expect(state.favoriteFoods.single.code, code);
      await state.removeRecentProduct(code);
      final reopened = AppState.forTesting();
      await reopened.load();
      await open(reopened);
      expect(reopened.recentProducts, isEmpty);
      await tester.tap(find.text('Favoriler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nutella'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Öğle yemeğine ekle'), findsOneWidget);
      await tester.tap(find.byTooltip('Favorilerden çıkar'));
      await tester.pumpAndSettle();
      expect(reopened.favoriteFoods, isEmpty);
      expect(reopened.todayEntries, isEmpty);
    },
  );
  test(
    'barcode image metadata persists and old snapshots stay readable',
    () async {
      final state = AppState.forTesting();
      await state.load();
      const url =
          'https://images.openfoodfacts.org/images/products/301/762/042/2003/front_en.879.400.jpg';
      await state.addFoodToMeal(
        MealType.lunch,
        product().withImage(url),
        1,
        source: FoodLogSource.barcode,
        sourceRef: code,
      );
      final reopened = AppState.forTesting();
      await reopened.load();
      expect(reopened.recentProducts.single.food.imageUrl, url);
      state.dispose();
      reopened.dispose();
    },
  );
}
