import 'food_search.dart';
import 'health_consent.dart';
import 'models.dart';
import 'recipe_pantry_catalog.dart';

/// Accent-tolerant pantry search, still respecting Turkish I casing.
String normalizePantrySearch(String text) => foldForSearch(text.trim())
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ö', 'o')
    .replaceAll('ş', 's')
    .replaceAll('ü', 'u');

List<String> searchPantryIngredients(String query) {
  final needle = normalizePantrySearch(query);
  return pantryIngredients.keys
      .where((id) {
        final item = pantryIngredients[id]!;
        return [
          item.label,
          ...item.aliases,
        ].any((label) => normalizePantrySearch(label).contains(needle));
      })
      .toList(growable: false);
}

class RecipeRecommendationPreferences {
  const RecipeRecommendationPreferences({
    this.meal,
    this.maxMinutes,
    this.equipment = const {},
  });
  final MealType? meal;
  final int? maxMinutes;

  /// Empty explicitly means no equipment filter, not an empty kitchen.
  final Set<RecipeEquipment> equipment;
}

class RecipeMatch {
  RecipeMatch({
    required this.recipe,
    required Iterable<String> matched,
    required Iterable<String> missing,
  }) : matched = List.unmodifiable(matched),
       missing = List.unmodifiable(missing);
  final Recipe recipe;
  final List<String> matched;
  final List<String> missing;
  bool get complete => missing.isEmpty;
  double get coverage => matched.length / (matched.length + missing.length);
}

/// Returns only catalog recipes with a meaningful ingredient match. Nothing
/// is persisted and no pantry staples or quantity sufficiency are assumed.
/// Unknown metadata is skipped; there is no permissive fallback.
List<RecipeMatch> recommendRecipes({
  required Iterable<Recipe> recipes,
  required Set<String> available,
  RecipeRecommendationPreferences preferences =
      const RecipeRecommendationPreferences(),
  Set<Allergen> avoidAllergens = const {},
  int? remainingKcal,
  int maxMissing = 3,
}) {
  if (maxMissing < 0) throw ArgumentError.value(maxMissing, 'maxMissing');
  if (preferences.maxMinutes != null && preferences.maxMinutes! <= 0) {
    throw ArgumentError.value(preferences.maxMinutes, 'maxMinutes');
  }
  if (available.isEmpty) return const [];
  final matches = <RecipeMatch>[];
  for (final recipe in recipes) {
    final spec = recipePantrySpecs[recipe.title];
    if (spec == null) continue;
    if (preferences.meal != null && !spec.meals.contains(preferences.meal)) {
      continue;
    }
    if (preferences.maxMinutes != null &&
        recipe.minutes > preferences.maxMinutes!) {
      continue;
    }
    if (preferences.equipment.isNotEmpty &&
        !spec.equipmentOptions.any(
          (option) => preferences.equipment.containsAll(option),
        )) {
      continue;
    }
    final listedIngredients = {
      ...spec.ingredients,
      ...spec.optionalIngredients,
    };
    if (listedIngredients.any((id) => pantryIngredients[id] == null)) continue;
    if (listedIngredients.any(
      (id) => pantryIngredients[id]!.allergens.any(avoidAllergens.contains),
    )) {
      continue;
    }
    final matched = spec.ingredients.intersection(available);
    if (!matched.any((id) => !pantryIngredients[id]!.basic)) continue;
    final missing = spec.ingredients.difference(available);
    if (missing.length > maxMissing) continue;
    matches.add(
      RecipeMatch(recipe: recipe, matched: matched, missing: missing),
    );
  }
  matches.sort((a, b) {
    var order = a.missing.length.compareTo(b.missing.length);
    if (order != 0) return order;
    order = b.coverage.compareTo(a.coverage);
    if (order != 0) return order;
    if (remainingKcal != null && remainingKcal > 0) {
      final fitsA = a.recipe.calories <= remainingKcal;
      final fitsB = b.recipe.calories <= remainingKcal;
      if (fitsA != fitsB) return fitsA ? -1 : 1;
    }
    final densityA = a.recipe.calories > 0
        ? a.recipe.proteinG / a.recipe.calories
        : 0.0;
    final densityB = b.recipe.calories > 0
        ? b.recipe.proteinG / b.recipe.calories
        : 0.0;
    order = densityB.compareTo(densityA);
    if (order != 0) return order;
    order = a.recipe.minutes.compareTo(b.recipe.minutes);
    return order != 0 ? order : a.recipe.title.compareTo(b.recipe.title);
  });
  return List.unmodifiable(matches);
}
