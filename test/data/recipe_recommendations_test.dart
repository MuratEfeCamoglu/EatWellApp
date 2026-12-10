import 'package:denge/data/health_consent.dart';
import 'package:denge/data/models.dart';
import 'package:denge/data/recipe_pantry_catalog.dart';
import 'package:denge/data/recipe_recommendations.dart';
import 'package:denge/data/recipes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Recipe recipe(String title) =>
      allRecipes.singleWhere((r) => r.title == title);
  const menemen = {
    'egg',
    'tomato',
    'greenPepper',
    'oliveOil',
    'salt',
    'chilli',
  };
  List<RecipeMatch> match(
    String title, {
    Set<String>? available,
    RecipeRecommendationPreferences preferences =
        const RecipeRecommendationPreferences(),
    Set<Allergen> allergens = const {},
  }) => recommendRecipes(
    recipes: [recipe(title)],
    available: available ?? recipePantrySpecs[title]!.ingredients,
    preferences: preferences,
    avoidAllergens: allergens,
  );

  test(
    'every bundled recipe has complete, internally valid matching metadata',
    () {
      expect(allRecipes, hasLength(51));
      expect(
        recipePantrySpecs.keys.toSet(),
        allRecipes.map((r) => r.title).toSet(),
      );
      for (final spec in recipePantrySpecs.values) {
        expect(spec.ingredients, isNotEmpty);
        expect(
          spec.ingredients.intersection(spec.optionalIngredients),
          isEmpty,
        );
        expect(
          pantryIngredients.keys.toSet().containsAll({
            ...spec.ingredients,
            ...spec.optionalIngredients,
          }),
          isTrue,
        );
        expect(spec.meals, isNotEmpty);
        expect(spec.equipmentOptions, isNotEmpty);
      }
    },
  );
  test('search normalizes Turkish casing, accents and whitespace', () {
    expect(normalizePantrySearch('  ÇİĞ SÜT  '), 'cig sut');
    expect(normalizePantrySearch(''), isEmpty);
    expect(searchPantryIngredients('YUMURTA'), contains('egg'));
    expect(searchPantryIngredients('sarimsak'), contains('garlic'));
    expect(searchPantryIngredients('yeşil biber'), contains('greenPepper'));
    expect(searchPantryIngredients(''), hasLength(pantryIngredients.length));
    expect(searchPantryIngredients('bilinmeyen malzeme'), isEmpty);
  });
  test('cooked and raw pulses, meat cuts and breads stay distinct', () {
    expect(searchPantryIngredients('haşlanmış nohut'), ['cookedChickpeas']);
    expect(searchPantryIngredients('dana kıyma'), ['mince']);
    expect(searchPantryIngredients('tam buğday'), ['wholeBread']);
    expect(
      match(
        'Etli Nohut',
        available: {
          'cookedChickpeas',
          'beef',
          'onion',
          'tomatoPaste',
          'butter',
        },
      ).single.missing,
      ['dryChickpeas'],
    );
  });
  test('complete and partial matches report all required ingredients', () {
    final complete = match('Menemen', available: menemen).single;
    expect(complete.complete, isTrue);
    expect(complete.coverage, 1);
    expect(complete.matched.toSet(), menemen);
    final partial = match(
      'Menemen',
      available: {...menemen}..remove('chilli'),
    ).single;
    expect(partial.complete, isFalse);
    expect(partial.missing, ['chilli']);
    expect(partial.coverage, closeTo(5 / 6, 0.0001));
    expect(() => partial.missing.add('water'), throwsUnsupportedError);
  });
  test('empty pantry and basic ingredients alone suggest nothing', () {
    for (final pantry in [
      <String>{},
      {'salt', 'water', 'oil', 'oliveOil', 'chilli'},
    ]) {
      expect(recommendRecipes(recipes: allRecipes, available: pantry), isEmpty);
    }
  });
  test('no staples are silently assumed; maximum missing is inclusive', () {
    expect(
      match(
        'Menemen',
        available: {'egg', 'tomato', 'greenPepper'},
      ).single.missing.toSet(),
      {'oliveOil', 'salt', 'chilli'},
    );
    expect(match('Menemen', available: {'egg', 'tomato'}), isEmpty);
    expect(
      recommendRecipes(
        recipes: [recipe('Menemen')],
        available: menemen,
        maxMissing: 0,
      ),
      hasLength(1),
    );
    expect(
      recommendRecipes(
        recipes: [recipe('Menemen')],
        available: {...menemen}..remove('salt'),
        maxMissing: 0,
      ),
      isEmpty,
    );
  });
  test('unknown pantry items are ignored and unknown recipes are skipped', () {
    expect(
      match('Menemen', available: {...menemen, 'unknown'}).single.complete,
      isTrue,
    );
    const unknown = Recipe(
      title: 'Yeni tarif',
      proteinG: 0,
      carbsG: 0,
      fatG: 0,
      description: '',
      minutes: 5,
      calories: 10,
      tag: '',
      ingredients: [],
      steps: [],
    );
    expect(recommendRecipes(recipes: [unknown], available: menemen), isEmpty);
  });
  test('meal and inclusive preparation time filters are applied', () {
    expect(
      match(
        'Menemen',
        preferences: const RecipeRecommendationPreferences(
          meal: MealType.breakfast,
          maxMinutes: 15,
        ),
      ),
      hasLength(1),
    );
    expect(
      match(
        'Menemen',
        preferences: const RecipeRecommendationPreferences(
          meal: MealType.lunch,
        ),
      ),
      isEmpty,
    );
    expect(
      match(
        'Menemen',
        preferences: const RecipeRecommendationPreferences(maxMinutes: 14),
      ),
      isEmpty,
    );
  });
  test('any complete alternative equipment set can match', () {
    for (final item in [RecipeEquipment.oven, RecipeEquipment.grill]) {
      expect(
        match(
          'Tavuk Şiş',
          preferences: RecipeRecommendationPreferences(equipment: {item}),
        ),
        hasLength(1),
      );
    }
    expect(
      match(
        'Tavuk Şiş',
        preferences: const RecipeRecommendationPreferences(
          equipment: {RecipeEquipment.stove},
        ),
      ),
      isEmpty,
    );
    expect(match('Tavuk Şiş'), hasLength(1));
  });
  test('all equipment in a method is needed; no-cook recipes need none', () {
    expect(
      match(
        'Fırın Makarna',
        preferences: const RecipeRecommendationPreferences(
          equipment: {RecipeEquipment.oven},
        ),
      ),
      isEmpty,
    );
    expect(
      match(
        'Fırın Makarna',
        preferences: const RecipeRecommendationPreferences(
          equipment: {RecipeEquipment.oven, RecipeEquipment.stove},
        ),
      ),
      hasLength(1),
    );
    expect(
      match(
        'Cacık',
        preferences: const RecipeRecommendationPreferences(
          equipment: {RecipeEquipment.grill},
        ),
      ),
      hasLength(1),
    );
  });
  for (final entry in {
    'Menemen': Allergen.egg,
    'Çılbır': Allergen.milk,
    'Kısır': Allergen.gluten,
    'Fırında Somon ve Kuşkonmaz': Allergen.fish,
    'Badem ve Kuru Kayısı Karışımı': Allergen.treeNut,
    'Humus': Allergen.sesame,
    'Kabak Tatlısı': Allergen.milk,
    'Ezogelin Çorbası': Allergen.milk,
    'Muhallebi': Allergen.peanut,
  }.entries) {
    test(
      '${entry.value.name} excludes ${entry.key}, including optional toppings',
      () {
        expect(match(entry.key, allergens: {entry.value}), isEmpty);
      },
    );
  }
  test('optional toppings are not missing ingredients', () {
    expect(match('Kabak Tatlısı').single.complete, isTrue);
    expect(match('Kabak Tatlısı', allergens: {Allergen.sesame}), isEmpty);
    expect(
      match('Menemen', allergens: {Allergen.milk}).single.complete,
      isTrue,
    );
  });
  test('prepared egg and equipment declared in recipe steps are respected', () {
    expect(
      match(
        'Avokadolu Tam Buğday Tost',
        available: {'wholeBread', 'avocado', 'egg', 'lemon', 'salt', 'chilli'},
      ).single.missing,
      ['boiledEgg'],
    );
    for (final title in ['Mercimek Çorbası', 'Domates Çorbası']) {
      expect(
        match(
          title,
          preferences: const RecipeRecommendationPreferences(
            equipment: {RecipeEquipment.stove},
          ),
        ),
        isEmpty,
      );
      expect(
        match(
          title,
          preferences: const RecipeRecommendationPreferences(
            equipment: {RecipeEquipment.stove, RecipeEquipment.blender},
          ),
        ),
        hasLength(1),
      );
    }
    expect(
      match(
        'Tavuklu Sezar Salata',
        preferences: const RecipeRecommendationPreferences(
          equipment: {RecipeEquipment.grill},
        ),
      ),
      isEmpty,
    );
  });
  test(
    'complete matches precede partials; budget only ranks and never hides',
    () {
      final matches = recommendRecipes(
        recipes: [recipe('Çılbır'), recipe('Menemen')],
        available: {...menemen, 'yogurt', 'garlic', 'butter'},
        remainingKcal: 1,
      );
      expect(matches.map((m) => m.recipe.title), ['Menemen', 'Çılbır']);
      expect(matches.last.missing, ['vinegar']);
      expect(() => matches.clear(), throwsUnsupportedError);
    },
  );
  test('ties are deterministic regardless of input catalog order', () {
    final all = pantryIngredients.keys.toSet();
    List<String> titles(Iterable<Recipe> recipes) => recommendRecipes(
      recipes: recipes,
      available: all,
      remainingKcal: 300,
    ).map((m) => m.recipe.title).toList();
    expect(titles(allRecipes.reversed), titles(allRecipes));
  });
  test(
    'remaining calories rank equally complete matches without excluding either',
    () {
      final pantry = {...menemen, 'yogurt', 'garlic', 'butter', 'vinegar'};
      List<String> titles(int remaining) => recommendRecipes(
        recipes: [recipe('Menemen'), recipe('Çılbır')],
        available: pantry,
        remainingKcal: remaining,
      ).map((match) => match.recipe.title).toList();
      expect(titles(300), ['Menemen', 'Çılbır']);
      expect(titles(0), ['Çılbır', 'Menemen']);
      expect(titles(-10), titles(0));
    },
  );
  test(
    'invalid missing/time limits fail explicitly, even with an empty pantry',
    () {
      expect(
        () => recommendRecipes(
          recipes: allRecipes,
          available: {},
          maxMissing: -1,
        ),
        throwsArgumentError,
      );
      for (final minutes in [0, -1]) {
        expect(
          () => recommendRecipes(
            recipes: allRecipes,
            available: {},
            preferences: RecipeRecommendationPreferences(maxMinutes: minutes),
          ),
          throwsArgumentError,
        );
      }
    },
  );
}
