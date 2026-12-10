import 'package:denge/data/app_state.dart';
import 'package:denge/data/health_consent.dart';
import 'package:denge/data/models.dart';
import 'package:denge/data/recipe_pantry_catalog.dart';
import 'package:denge/screens/food/food_detail_screen.dart';
import 'package:denge/screens/recipes/recipe_detail_screen.dart';
import 'package:denge/screens/recipes/recipe_recommendation_screen.dart';
import 'package:denge/screens/recipes/recipes_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppState state;
  final next = find.byKey(const ValueKey('pantry-continue'));
  final search = find.byKey(const ValueKey('pantry-search'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    state = AppState.forTesting()..clock = () => DateTime(2026, 12, 11, 12);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool dark = false,
    double scale = 1,
    Size size = const Size(390, 844),
    AllergyProfile? allergies,
    bool recipes = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await state.load();
    if (allergies != null) state.allergies = allergies;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: recipes
              ? const RecipesScreen()
              : const RecipeRecommendationScreen(
                  initialMeal: MealType.breakfast,
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, List<String> ids) async {
    for (final id in ids) {
      await tester.ensureVisible(search);
      await tester.enterText(search, pantryIngredients[id]!.label);
      await tester.pumpAndSettle();
      final option = find.byKey(ValueKey('pantry-$id'));
      await tester.scrollUntilVisible(
        option,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
    }
  }

  Future<void> advance(WidgetTester tester) async {
    await tester.tap(next);
    await tester.pumpAndSettle();
  }

  Future<void> showMenemen(WidgetTester tester, {bool partial = false}) async {
    await choose(tester, [
      'egg',
      'tomato',
      'greenPepper',
      'oliveOil',
      'salt',
      if (!partial) 'chilli',
    ]);
    await advance(tester);
    await advance(tester);
  }

  testWidgets('empty pantry cannot advance and does not write records', (
    tester,
  ) async {
    await pump(tester);
    expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
    expect(state.todayEntries, isEmpty);
    expect(state.customFoods, isEmpty);
    await tester.enterText(search, 'olmayan malzeme');
    await tester.pumpAndSettle();
    expect(find.textContaining('Bu isimle malzeme bulunamadı'), findsOneWidget);
  });
  testWidgets(
    'recommendation, detail and portion selection do not log before confirmation',
    (tester) async {
      await pump(tester);
      await showMenemen(tester);
      expect(find.textContaining('Malzemeleri tamam ('), findsOneWidget);
      expect(state.todayEntries, isEmpty);
      await tester.ensureVisible(find.text('Menemen'));
      await tester.tap(find.text('Menemen'));
      await tester.pumpAndSettle();
      expect(find.byType(RecipeDetailScreen), findsOneWidget);
      expect(state.todayEntries, isEmpty);
      await tester.tap(find.text('Porsiyon ve öğün seç'));
      await tester.pumpAndSettle();
      expect(find.byType(FoodDetailScreen), findsOneWidget);
      expect(state.todayEntries, isEmpty);
      await tester.ensureVisible(find.byIcon(Icons.add_rounded).first);
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Kahvaltıya ekle'));
      await tester.pumpAndSettle();
      final entry = state.todayEntries.single;
      expect(entry.meal, MealType.breakfast);
      expect(entry.source, FoodLogSource.recipe);
      expect(entry.amount, 1.5);
      expect(entry.kcal, 420);
      expect(entry.proteinG, 21);
      expect(state.customFoods, isEmpty);
    },
  );
  testWidgets('partial match shows the actual missing ingredient', (
    tester,
  ) async {
    await pump(tester);
    await showMenemen(tester, partial: true);
    final missing = find.byKey(const ValueKey('missing-Menemen'));
    await tester.ensureVisible(missing);
    expect(tester.widget<Text>(missing).data, 'Eksik: Pul biber');
    expect(find.textContaining('Az malzemesi eksik ('), findsOneWidget);
  });
  testWidgets(
    'profile allergens filter recommendations and other notes are disclosed',
    (tester) async {
      await pump(
        tester,
        allergies: AllergyProfile(
          allergens: {Allergen.egg},
          otherNote: 'Çilek',
        ),
      );
      await choose(tester, ['egg']);
      await advance(tester);
      await tester.scrollUntilVisible(
        find.textContaining('Diğer alerji notun otomatik'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Diğer alerji notun otomatik'),
        findsOneWidget,
      );
      await advance(tester);
      expect(find.text('Menemen'), findsNothing);
      expect(find.text('Bu tercihlerle tarif bulamadık'), findsOneWidget);
    },
  );
  testWidgets('back navigation retains ingredients and preferences', (
    tester,
  ) async {
    await pump(tester);
    await choose(tester, ['egg']);
    await advance(tester);
    await tester.tap(find.text('15 dk'));
    await tester.pumpAndSettle();
    await advance(tester);
    await tester.tap(find.text('Tercihleri değiştir'));
    await tester.pumpAndSettle();
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '15 dk'),
    );
    expect(chip.selected, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 malzeme seçildi'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(find.byKey(const ValueKey('pantry-egg')))
          .value,
      isTrue,
    );
  });
  testWidgets('favorites use the existing store without a diary entry', (
    tester,
  ) async {
    await pump(tester);
    await showMenemen(tester);
    final favorite = find.byTooltip('Favorilere ekle').first;
    await tester.ensureVisible(favorite);
    await tester.tap(favorite);
    await tester.pumpAndSettle();
    expect(state.favoriteRecipes, contains('Menemen'));
    expect(state.todayEntries, isEmpty);
  });
  testWidgets('recipes tab opens the same wizard with no meal restriction', (
    tester,
  ) async {
    await pump(tester, recipes: true);
    await tester.tap(find.text('Malzemelerimle tarif bul'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RecipeRecommendationScreen>(
            find.byType(RecipeRecommendationScreen),
          )
          .initialMeal,
      isNull,
    );
    expect(state.todayEntries, isEmpty);
  });
  for (final dark in [false, true]) {
    testWidgets(
      'ingredient selection remains usable above keyboard, dark=$dark',
      (tester) async {
        await pump(tester, dark: dark, scale: 1.6, size: const Size(320, 640));
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        await choose(tester, ['egg']);
        expect(tester.takeException(), isNull);
        expect(next.hitTestable(), findsOneWidget);
        expect(tester.widget<ElevatedButton>(next).onPressed, isNotNull);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        await advance(tester);
        expect(find.text('Nasıl bir tarif olsun?'), findsOneWidget);
      },
    );
    testWidgets(
      'all wizard steps fit narrow screens and large text, dark=$dark',
      (tester) async {
        await pump(tester, dark: dark, scale: 1.6, size: const Size(320, 640));
        expect(tester.takeException(), isNull);
        await choose(tester, ['egg']);
        expect(tester.takeException(), isNull);
        expect(next.hitTestable(), findsOneWidget);
        await advance(tester);
        await tester.scrollUntilVisible(
          find.text('Tost makinesi'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(
          tester.element(find.text('Tost makinesi')),
          alignment: 0.3,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tost makinesi'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await advance(tester);
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('edit-pantry')).hitTestable(),
          findsOneWidget,
        );
      },
    );
  }
}
