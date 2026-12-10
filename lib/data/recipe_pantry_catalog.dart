import 'health_consent.dart';
import 'models.dart';

/// Canonical identities are independent of quantities and display wording.
/// Ground meat, whole meat, fresh peppers and their pastes stay distinct.
class PantryIngredient {
  const PantryIngredient(
    this.label, {
    this.aliases = const [],
    this.allergens = const {},
    this.basic = false,
  });

  final String label;
  final List<String> aliases;
  final Set<Allergen> allergens;
  final bool basic;
}

const pantryIngredients = <String, PantryIngredient>{
  'egg': PantryIngredient('Yumurta', allergens: {Allergen.egg}),
  'boiledEgg': PantryIngredient('Haşlanmış yumurta', allergens: {Allergen.egg}),
  'tomato': PantryIngredient('Domates'),
  'greenPepper': PantryIngredient('Sivri biber', aliases: ['yeşil biber']),
  'redPepper': PantryIngredient('Kapya biber', aliases: ['kırmızı biber']),
  'oliveOil': PantryIngredient('Zeytinyağı', basic: true),
  'oil': PantryIngredient('Sıvı yağ', aliases: ['ayçiçek yağı'], basic: true),
  'salt': PantryIngredient('Tuz', basic: true),
  'water': PantryIngredient('Su', basic: true),
  'chilli': PantryIngredient('Pul biber', basic: true),
  'blackPepper': PantryIngredient('Karabiber', basic: true),
  'yogurt': PantryIngredient(
    'Yoğurt / süzme yoğurt',
    allergens: {Allergen.milk},
  ),
  'garlic': PantryIngredient('Sarımsak'),
  'butter': PantryIngredient('Tereyağı', allergens: {Allergen.milk}),
  'vinegar': PantryIngredient('Sirke'),
  'oats': PantryIngredient('Yulaf', allergens: {Allergen.gluten}),
  'milk': PantryIngredient('Süt', allergens: {Allergen.milk}),
  'banana': PantryIngredient('Muz'),
  'blueberry': PantryIngredient('Yaban mersini'),
  'honey': PantryIngredient('Bal'),
  'bread': PantryIngredient('Ekmek', allergens: {Allergen.gluten}),
  'wholeBread': PantryIngredient(
    'Tam buğday ekmeği',
    allergens: {Allergen.gluten},
  ),
  'avocado': PantryIngredient('Avokado'),
  'lemon': PantryIngredient('Limon / limon suyu'),
  'flour': PantryIngredient(
    'Un',
    aliases: ['buğday unu'],
    allergens: {Allergen.gluten},
  ),
  'bakingPowder': PantryIngredient('Kabartma tozu'),
  'sugar': PantryIngredient('Şeker', aliases: ['toz şeker']),
  'yufka': PantryIngredient('Yufka', allergens: {Allergen.gluten}),
  'whiteCheese': PantryIngredient('Beyaz peynir', allergens: {Allergen.milk}),
  'parsley': PantryIngredient('Maydanoz'),
  'mushroom': PantryIngredient('Mantar'),
  'kasar': PantryIngredient('Kaşar peyniri', allergens: {Allergen.milk}),
  'zucchini': PantryIngredient('Kabak', aliases: ['sakız kabağı']),
  'dill': PantryIngredient('Dereotu'),
  'springOnion': PantryIngredient('Taze soğan'),
  'redLentil': PantryIngredient('Kırmızı mercimek'),
  'onion': PantryIngredient('Soğan'),
  'redOnion': PantryIngredient('Kırmızı soğan'),
  'carrot': PantryIngredient('Havuç'),
  'cumin': PantryIngredient('Kimyon', basic: true),
  'rice': PantryIngredient('Pirinç', aliases: ['baldo pirinç']),
  'fineBulgur': PantryIngredient('İnce bulgur', allergens: {Allergen.gluten}),
  'bulgur': PantryIngredient('Pilavlık bulgur', allergens: {Allergen.gluten}),
  'tomatoPaste': PantryIngredient('Domates salçası'),
  'pepperPaste': PantryIngredient('Biber salçası'),
  'mint': PantryIngredient('Nane / kuru nane', basic: true),
  'tarhana': PantryIngredient(
    'Tarhana',
    allergens: {Allergen.gluten, Allergen.milk},
  ),
  'chickenLeg': PantryIngredient('Tavuk but'),
  'chickenBreast': PantryIngredient('Tavuk göğsü'),
  'vermicelli': PantryIngredient('Tel şehriye', allergens: {Allergen.gluten}),
  'orzo': PantryIngredient('Arpa şehriye', allergens: {Allergen.gluten}),
  'salmon': PantryIngredient('Somon', allergens: {Allergen.fish}),
  'asparagus': PantryIngredient('Kuşkonmaz'),
  'mince': PantryIngredient('Kıyma', aliases: ['dana kıyma']),
  'breadcrumbs': PantryIngredient('Galeta unu', allergens: {Allergen.gluten}),
  'thyme': PantryIngredient('Kekik', basic: true),
  'potato': PantryIngredient('Patates'),
  'eggplant': PantryIngredient('Patlıcan', aliases: ['bostan patlıcan']),
  'dryBeans': PantryIngredient('Kuru fasulye'),
  'cookedChickpeas': PantryIngredient('Haşlanmış nohut'),
  'dryChickpeas': PantryIngredient('Kuru nohut'),
  'yeast': PantryIngredient('Maya', aliases: ['instant maya']),
  'isot': PantryIngredient('İsot', basic: true),
  'lettuce': PantryIngredient('Göbek marul'),
  'parmesan': PantryIngredient('Parmesan', allergens: {Allergen.milk}),
  'mustard': PantryIngredient('Hardal'),
  'pomegranateSyrup': PantryIngredient('Nar ekşisi'),
  'cucumber': PantryIngredient('Salatalık'),
  'lamb': PantryIngredient('Kuzu kuşbaşı'),
  'beef': PantryIngredient('Dana kuşbaşı'),
  'pasta': PantryIngredient(
    'Makarna',
    allergens: {Allergen.gluten, Allergen.egg},
  ),
  'chickenStock': PantryIngredient('Tavuk suyu'),
  'leek': PantryIngredient('Pırasa'),
  'greenBeans': PantryIngredient('Taze fasulye'),
  'dryBroadBeans': PantryIngredient('Kuru bakla'),
  'tahini': PantryIngredient('Tahin', allergens: {Allergen.sesame}),
  'almond': PantryIngredient('Badem', allergens: {Allergen.treeNut}),
  'driedApricot': PantryIngredient('Kuru kayısı'),
  'riceFlour': PantryIngredient('Pirinç unu'),
  'vanilla': PantryIngredient('Vanilya'),
  'pumpkin': PantryIngredient('Bal kabağı'),
  'walnut': PantryIngredient('Ceviz', allergens: {Allergen.treeNut}),
  'cream': PantryIngredient('Kaymak', allergens: {Allergen.milk}),
  'gullac': PantryIngredient('Güllaç yaprağı', allergens: {Allergen.gluten}),
  'roseWater': PantryIngredient('Gül suyu'),
  'pomegranate': PantryIngredient('Nar'),
  'semolina': PantryIngredient('İrmik', allergens: {Allergen.gluten}),
  'pineNut': PantryIngredient('Çam fıstığı', allergens: {Allergen.treeNut}),
  'quince': PantryIngredient('Ayva', aliases: ['ayva çekirdeği']),
  'clove': PantryIngredient('Karanfil', basic: true),
  'starch': PantryIngredient('Nişasta', allergens: {Allergen.gluten}),
  // The serving step does not specify peanut vs pistachio; exclude both
  // allergy groups rather than guessing a safe substitution.
  'unspecifiedNut': PantryIngredient(
    'Fıstık (türü belirtilmemiş)',
    allergens: {Allergen.peanut, Allergen.treeNut},
  ),
};

enum RecipeEquipment {
  stove('Ocak'),
  oven('Fırın'),
  grill('Izgara'),
  toaster('Tost makinesi'),
  blender('Blender'),
  kettle('Su ısıtıcısı');

  const RecipeEquipment(this.label);
  final String label;
}

class RecipePantrySpec {
  const RecipePantrySpec(
    this.ingredients, {
    this.optionalIngredients = const {},
    this.meals = _mainMeals,
    this.equipmentOptions = const [
      {RecipeEquipment.stove},
    ],
  });

  final Set<String> ingredients;
  final Set<String> optionalIngredients;
  final Set<MealType> meals;

  /// Each set is a complete way to prepare the recipe. Any one can match.
  final List<Set<RecipeEquipment>> equipmentOptions;
}

const _mainMeals = {MealType.lunch, MealType.dinner};
const _breakfast = {MealType.breakfast};
const _snack = {MealType.snack};
const _stove = RecipeEquipment.stove;
const _oven = RecipeEquipment.oven;
const _grill = RecipeEquipment.grill;
const _blender = RecipeEquipment.blender;

/// Audited against the bundled ingredient lists and preparation steps, not inferred with substring
/// matching. Optional toppings are not required; their allergens still count.
/// Prepared ingredients (e.g. boiled chickpeas) retain their own identities.
const recipePantrySpecs = <String, RecipePantrySpec>{
  'Menemen': RecipePantrySpec({
    'egg',
    'tomato',
    'greenPepper',
    'oliveOil',
    'salt',
    'chilli',
  }, meals: _breakfast),
  'Çılbır': RecipePantrySpec({
    'egg',
    'yogurt',
    'garlic',
    'butter',
    'chilli',
    'vinegar',
  }, meals: _breakfast),
  'Yulaflı Meyveli Kase': RecipePantrySpec(
    {'oats', 'milk', 'banana', 'blueberry', 'honey'},
    meals: _breakfast,
    equipmentOptions: [{}],
  ),
  'Avokadolu Tam Buğday Tost': RecipePantrySpec(
    {'wholeBread', 'avocado', 'boiledEgg', 'lemon', 'salt', 'chilli'},
    meals: _breakfast,
    equipmentOptions: [
      {_stove},
      {RecipeEquipment.toaster},
    ],
  ),
  'Pankek': RecipePantrySpec({
    'flour',
    'milk',
    'egg',
    'bakingPowder',
    'sugar',
    'butter',
  }, meals: _breakfast),
  'Sigara Böreği': RecipePantrySpec({
    'yufka',
    'whiteCheese',
    'parsley',
    'oil',
  }, meals: _breakfast),
  'Mantarlı Omlet': RecipePantrySpec({
    'egg',
    'mushroom',
    'kasar',
    'butter',
    'salt',
    'blackPepper',
    'parsley',
  }, meals: _breakfast),
  'Yumurtalı Ekmek': RecipePantrySpec({
    'bread',
    'egg',
    'milk',
    'salt',
    'oil',
  }, meals: _breakfast),
  'Mücver': RecipePantrySpec({
    'zucchini',
    'egg',
    'whiteCheese',
    'flour',
    'dill',
    'springOnion',
    'oil',
  }, meals: _breakfast),
  'Mercimek Çorbası': RecipePantrySpec(
    {
      'redLentil',
      'onion',
      'carrot',
      'flour',
      'water',
      'butter',
      'cumin',
      'chilli',
    },
    equipmentOptions: [
      {_stove, _blender},
    ],
  ),
  'Ezogelin Çorbası': RecipePantrySpec({
    'redLentil',
    'rice',
    'fineBulgur',
    'tomatoPaste',
    'onion',
    'mint',
    'chilli',
    'butter',
  }),
  'Yayla Çorbası': RecipePantrySpec({
    'rice',
    'yogurt',
    'egg',
    'flour',
    'butter',
    'mint',
  }),
  'Tarhana Çorbası': RecipePantrySpec({
    'tarhana',
    'tomatoPaste',
    'butter',
    'water',
    'mint',
    'chilli',
  }),
  'Tavuk Suyu Çorbası': RecipePantrySpec({
    'chickenLeg',
    'vermicelli',
    'carrot',
    'egg',
    'lemon',
  }),
  'Domates Çorbası': RecipePantrySpec(
    {'tomato', 'tomatoPaste', 'flour', 'butter', 'milk', 'kasar'},
    equipmentOptions: [
      {_stove, _blender},
    ],
  ),
  'Fırında Somon ve Kuşkonmaz': RecipePantrySpec(
    {'salmon', 'asparagus', 'oliveOil', 'lemon', 'salt', 'blackPepper'},
    equipmentOptions: [
      {_oven},
    ],
  ),
  'Izgara Köfte': RecipePantrySpec(
    {
      'mince',
      'onion',
      'breadcrumbs',
      'cumin',
      'salt',
      'blackPepper',
      'parsley',
    },
    equipmentOptions: [
      {_grill},
    ],
  ),
  'Tavuk Şiş': RecipePantrySpec(
    {
      'chickenBreast',
      'yogurt',
      'pepperPaste',
      'oliveOil',
      'garlic',
      'thyme',
      'chilli',
      'salt',
    },
    equipmentOptions: [
      {_grill},
      {_oven},
    ],
  ),
  'Fırında Tavuklu Sebze': RecipePantrySpec(
    {
      'chickenLeg',
      'potato',
      'zucchini',
      'redPepper',
      'onion',
      'oliveOil',
      'thyme',
      'salt',
    },
    equipmentOptions: [
      {_oven},
    ],
  ),
  'Karnıyarık': RecipePantrySpec(
    {'eggplant', 'mince', 'onion', 'tomato', 'greenPepper', 'tomatoPaste'},
    equipmentOptions: [
      {_stove, _oven},
    ],
  ),
  'İmam Bayıldı': RecipePantrySpec({
    'eggplant',
    'onion',
    'tomato',
    'garlic',
    'oliveOil',
    'parsley',
    'sugar',
    'salt',
  }),
  'Kuru Fasulye': RecipePantrySpec({
    'dryBeans',
    'onion',
    'tomatoPaste',
    'pepperPaste',
    'butter',
    'salt',
    'chilli',
  }),
  'Nohutlu Bulgur Pilavı': RecipePantrySpec({
    'bulgur',
    'cookedChickpeas',
    'onion',
    'tomato',
    'pepperPaste',
    'oliveOil',
  }),
  'Mantı': RecipePantrySpec({
    'flour',
    'egg',
    'mince',
    'onion',
    'yogurt',
    'garlic',
    'butter',
    'chilli',
    'mint',
  }),
  'Lahmacun': RecipePantrySpec(
    {
      'flour',
      'yeast',
      'mince',
      'tomato',
      'onion',
      'greenPepper',
      'parsley',
      'pepperPaste',
      'chilli',
      'isot',
      'salt',
    },
    equipmentOptions: [
      {_oven},
    ],
  ),
  'Tavuklu Sezar Salata': RecipePantrySpec(
    {
      'chickenBreast',
      'lettuce',
      'parmesan',
      'wholeBread',
      'yogurt',
      'mustard',
      'lemon',
    },
    equipmentOptions: [
      {_grill, _oven},
    ],
  ),
  'Mercimek Köftesi': RecipePantrySpec({
    'redLentil',
    'fineBulgur',
    'onion',
    'parsley',
    'springOnion',
    'mint',
    'tomatoPaste',
    'cumin',
    'chilli',
  }),
  'Kısır': RecipePantrySpec(
    {
      'fineBulgur',
      'pepperPaste',
      'pomegranateSyrup',
      'oliveOil',
      'parsley',
      'springOnion',
      'mint',
      'lemon',
      'salt',
      'chilli',
    },
    equipmentOptions: [
      {_stove},
      {RecipeEquipment.kettle},
    ],
  ),
  'Nohut Salatası': RecipePantrySpec(
    {
      'cookedChickpeas',
      'cucumber',
      'tomato',
      'redOnion',
      'parsley',
      'lemon',
      'oliveOil',
    },
    equipmentOptions: [{}],
  ),
  'Tavuk Sote': RecipePantrySpec({
    'chickenBreast',
    'onion',
    'greenPepper',
    'redPepper',
    'tomato',
    'pepperPaste',
    'oliveOil',
    'thyme',
  }),
  'İzmir Köfte': RecipePantrySpec(
    {
      'mince',
      'onion',
      'bread',
      'potato',
      'greenPepper',
      'tomato',
      'tomatoPaste',
      'cumin',
      'salt',
      'blackPepper',
    },
    equipmentOptions: [
      {_stove, _oven},
    ],
  ),
  'Kadınbudu Köfte': RecipePantrySpec({
    'mince',
    'rice',
    'onion',
    'egg',
    'flour',
    'oil',
    'salt',
    'blackPepper',
    'cumin',
  }),
  'Hünkar Beğendi': RecipePantrySpec({
    'lamb',
    'onion',
    'tomato',
    'eggplant',
    'butter',
    'flour',
    'milk',
    'kasar',
  }),
  'Musakka': RecipePantrySpec(
    {'eggplant', 'mince', 'onion', 'tomato', 'greenPepper', 'tomatoPaste'},
    equipmentOptions: [
      {_stove, _oven},
    ],
  ),
  'Fırın Makarna': RecipePantrySpec(
    {'pasta', 'milk', 'flour', 'butter', 'egg', 'kasar'},
    equipmentOptions: [
      {_stove, _oven},
    ],
  ),
  'Şehriyeli Pirinç Pilavı': RecipePantrySpec({
    'rice',
    'orzo',
    'butter',
    'chickenStock',
    'salt',
  }),
  'Etli Nohut': RecipePantrySpec({
    'dryChickpeas',
    'beef',
    'onion',
    'tomatoPaste',
    'butter',
  }),
  'Zeytinyağlı Pırasa': RecipePantrySpec({
    'leek',
    'carrot',
    'rice',
    'oliveOil',
    'sugar',
    'lemon',
  }),
  'Zeytinyağlı Taze Fasulye': RecipePantrySpec({
    'greenBeans',
    'onion',
    'tomato',
    'oliveOil',
    'sugar',
    'salt',
  }),
  'Şakşuka': RecipePantrySpec({
    'eggplant',
    'zucchini',
    'greenPepper',
    'tomato',
    'garlic',
    'oliveOil',
    'salt',
  }),
  'Fava': RecipePantrySpec(
    {'dryBroadBeans', 'onion', 'oliveOil', 'sugar', 'dill', 'lemon'},
    meals: _snack,
    equipmentOptions: [
      {_stove, _blender},
    ],
  ),
  'Cacık': RecipePantrySpec(
    {'yogurt', 'cucumber', 'garlic', 'mint', 'oliveOil'},
    meals: _snack,
    equipmentOptions: [{}],
  ),
  'Humus': RecipePantrySpec(
    {
      'cookedChickpeas',
      'tahini',
      'lemon',
      'garlic',
      'oliveOil',
      'cumin',
      'salt',
    },
    meals: _snack,
    equipmentOptions: [
      {_blender},
    ],
  ),
  'Badem ve Kuru Kayısı Karışımı': RecipePantrySpec(
    {'almond', 'driedApricot'},
    meals: _snack,
    equipmentOptions: [{}],
  ),
  'Fırın Sütlaç': RecipePantrySpec(
    {'milk', 'rice', 'sugar', 'riceFlour', 'vanilla'},
    meals: _snack,
    equipmentOptions: [
      {_stove, _oven},
    ],
  ),
  'Kabak Tatlısı': RecipePantrySpec(
    {'pumpkin', 'sugar', 'walnut'},
    optionalIngredients: {'cream', 'tahini'},
    meals: _snack,
  ),
  'Güllaç': RecipePantrySpec({
    'gullac',
    'milk',
    'sugar',
    'walnut',
    'roseWater',
    'pomegranate',
  }, meals: _snack),
  'İrmik Helvası': RecipePantrySpec({
    'semolina',
    'butter',
    'pineNut',
    'milk',
    'sugar',
  }, meals: _snack),
  'Ayva Tatlısı': RecipePantrySpec({
    'quince',
    'sugar',
    'water',
    'clove',
    'cream',
  }, meals: _snack),
  'Muhallebi': RecipePantrySpec(
    {'milk', 'sugar', 'riceFlour', 'starch', 'vanilla'},
    meals: _snack,
    optionalIngredients: {'unspecifiedNut'},
  ),
  'Revani': RecipePantrySpec(
    {
      'egg',
      'sugar',
      'yogurt',
      'semolina',
      'flour',
      'oil',
      'bakingPowder',
      'water',
      'lemon',
    },
    meals: _snack,
    equipmentOptions: [
      {_stove, _oven},
    ],
  ),
};
