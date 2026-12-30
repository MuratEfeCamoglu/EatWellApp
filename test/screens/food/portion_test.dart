import 'package:denge/data/app_state.dart';
import 'package:denge/data/barcode_history.dart';
import 'package:denge/data/db/app_database.dart';
import 'package:denge/data/food_measure.dart';
import 'package:denge/data/models.dart';
import 'package:denge/data/mock_data.dart';
import 'package:denge/data/product_lookup.dart';
import 'package:denge/data/stats/daily_summary.dart';
import 'package:denge/screens/search/search_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:drift/native.dart';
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
  FoodItem catalog(String name) =>
      MockData.searchResults.singleWhere((food) => food.name == name);

  test(
    'retired sample shortcuts are hidden without rewriting saved entries',
    () async {
      const legacy = RecentProduct(
        '8690504041218',
        FoodItem(
          name: 'Ayran (Şişe)',
          brand: 'Sütaş',
          caloriesPer100g: 38,
          proteinG: 1.7,
          carbsG: 2.6,
          fatG: 2,
          servingLabel: '1 şişe (250 ml)',
        ),
      );
      const recentKey = 'recent_barcodes_v1_local';
      const favoriteKey = 'favorite_foods_v1_local';
      SharedPreferences.setMockInitialValues({
        recentKey: [legacy.encode()],
        favoriteKey: [legacy.encode()],
      });
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final state = AppState.forTesting()
        ..clock = () => DateTime(2026, 10, 7, 12);
      addTearDown(state.dispose);
      await state.load(db: db);
      expect(state.recentProducts, isEmpty);
      expect(state.favoriteFoods, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(recentKey), [legacy.encode()]);
      expect(prefs.getStringList(favoriteKey), [legacy.encode()]);

      final entry = await state.addFoodToMeal(
        MealType.lunch,
        legacy.food,
        1,
        source: FoodLogSource.barcode,
        sourceRef: legacy.code,
      );
      final verified = MockData.barcodeCatalog[code]!;
      await state.toggleFavoriteFood(RecentProduct(code, verified));
      await state.addFoodToMeal(
        MealType.lunch,
        verified,
        0.15,
        source: FoodLogSource.barcode,
        sourceRef: code,
      );
      expect(state.todayEntries.singleWhere((e) => e.id == entry.id).kcal, 38);
      expect(state.favoriteFoods.single.code, code);
      expect(state.recentProducts.single.code, code);
      expect(prefs.getStringList(recentKey), contains(legacy.encode()));
      expect(prefs.getStringList(favoriteKey), contains(legacy.encode()));
      final reopened = AppState.forTesting()..clock = state.clock;
      addTearDown(reopened.dispose);
      await reopened.load(db: db);
      expect(
        reopened.todayEntries.map((e) => e.kcal),
        unorderedEquals([38, 81]),
      );
      expect(reopened.recentProducts.single.food.name, 'Nutella (400 g)');
    },
  );

  test('verified catalogue scales weight before rounding calories', () {
    final egg = catalog('Haşlanmış Yumurta');
    expect(egg.nutritionSourceId, 173424);
    expect(egg.servingLabel, '1 adet (50 g)');
    final gram = measuresFor(egg).singleWhere((unit) => unit.label == 'g');
    final date = DateTime(2026, 10, 7);
    FoodLogEntry byGrams(double grams) => FoodLogEntry.fromFood(
      egg,
      grams * gram.perUnit,
      MealType.breakfast,
      date,
    );

    expect(byGrams(50).kcal, 78);
    expect(byGrams(25).kcal, 39);
    expect(byGrams(100).kcal, 155);
    expect(byGrams(100).proteinG, closeTo(12.58, 0.00001));
    expect(byGrams(100).carbsG, closeTo(1.12, 0.00001));
    expect(byGrams(100).fatG, closeTo(10.61, 0.00001));

    final oats = catalog('Yulaf Ezmesi');
    final cup = measuresFor(
      oats,
    ).singleWhere((unit) => unit.label == 'su bardağı');
    expect(oats.kcalFor(cup.perUnit * 0.5), 152);
    expect(oats.kcalFor(cup.perUnit), 303);
    expect(catalog('Muz').kcalFor(1), 107);
    expect(catalog('Elma').kcalFor(1), 78);
    expect(catalog('Tahin').kcalFor(1), 89);
    final tahini = catalog('Tahin');
    expect(tahini.kcalFor(2), 179);
    final group = groupServings([
      for (final amount in [1.0, 2.0])
        FoodLogEntry.fromFood(tahini, amount, MealType.breakfast, date),
    ]).single;
    expect(group.amount, 3);
    expect(group.kcal, 268);
  });

  test('matched catalogue portions use the published gram or volume basis', () {
    final bread = catalog('Tam Buğday Ekmeği');
    expect(bread.kcalFor(1), 93);
    expect(bread.kcalFor(2), 187);
    expect(bread.proteinG, closeTo(3.633, 0.00001));

    final juice = catalog('Portakal Suyu');
    final millilitre = measuresFor(
      juice,
    ).singleWhere((unit) => unit.label == 'ml');
    expect(juice.kcalFor(100 * millilitre.perUnit), 49);
    expect(juice.kcalFor(1), 99);
    expect(juice.carbsG, closeTo(20.99, 0.01));
    expect(catalog('Maden Suyu').kcalFor(2), 0);
  });

  test(
    'editing a verified entry keeps precision and legacy totals stay frozen',
    () async {
      final state = AppState.forTesting();
      addTearDown(state.dispose);
      await state.load();
      final egg = catalog('Haşlanmış Yumurta');
      final oldEgg = FoodItem(
        name: egg.name,
        brand: egg.brand,
        servingLabel: egg.servingLabel,
        caloriesPer100g: 155,
        proteinG: 13,
        carbsG: 1.1,
        fatG: 11,
      );
      await state.addFoodToMeal(MealType.breakfast, oldEgg, 1);
      final legacy = state.todayEntries.single;
      expect(state.entryFoodBasis(legacy), isNull);
      await state.addFoodToMeal(MealType.breakfast, egg, 1);
      final fresh = state.todayEntries.singleWhere(
        (entry) => entry.id != legacy.id,
      );
      await state.updateEntry(fresh.id, amount: 2);

      final byId = {for (final e in state.todayEntries) e.id: e};
      expect(byId[legacy.id]?.kcal, 155);
      expect(byId[legacy.id]?.proteinG, 13);
      expect(byId[fresh.id]?.kcal, 155);
      expect(byId[fresh.id]?.proteinG, closeTo(12.58, 0.00001));
    },
  );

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
