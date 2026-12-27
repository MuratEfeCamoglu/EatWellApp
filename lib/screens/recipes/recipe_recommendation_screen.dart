import '../../widgets/day_summary_builder.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import '../../data/recipe_pantry_catalog.dart';
import '../../data/recipe_recommendations.dart';
import '../../router.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/form_parts.dart';
import '../../widgets/liquid_glass_chip_surface.dart';
import '../../widgets/liquid_glass_surface.dart';
import '../../widgets/section_card.dart';
import 'recipes_screen.dart';

const _mealNames = {
  MealType.breakfast: 'Kahvaltı',
  MealType.lunch: 'Öğle yemeği',
  MealType.dinner: 'Akşam yemeği',
  MealType.snack: 'Ara öğün',
};

/// A local, reversible pantry wizard over the existing recipe catalog.
/// Advancing or opening a suggestion never creates a diary or custom-food row.
class RecipeRecommendationScreen extends StatefulWidget {
  const RecipeRecommendationScreen({
    super.key,
    this.day,
    this.initialMeal,
    this.initialQuery = '',
  });
  final DateTime? day;
  final MealType? initialMeal;
  final String initialQuery;

  @override
  State<RecipeRecommendationScreen> createState() =>
      _RecipeRecommendationScreenState();
}

class _RecipeRecommendationScreenState
    extends State<RecipeRecommendationScreen> {
  late final _search = TextEditingController(text: widget.initialQuery);
  final _available = <String>{};
  final _equipment = <RecipeEquipment>{};
  late MealType? _meal = widget.initialMeal;
  int? _maxMinutes;
  int _stage = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _goTo(int stage) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _stage = stage);
  }

  void _back() {
    if (_stage == 0) {
      Navigator.of(context).pop();
    } else {
      _goTo(_stage - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: _stage == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Row(
                  children: [
                    AppBackButton(onPressed: _back),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        [
                          'Malzemelerim',
                          'Tercihler',
                          'Tarif önerileri',
                        ][_stage],
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('${_stage + 1} / 3', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Semantics(
                  label: 'Tarif önerisi, ${_stage + 1}. adım',
                  child: LinearProgressIndicator(
                    color: theme.colorScheme.primary,
                    backgroundColor: theme.colorScheme.onSurface.withValues(
                      alpha: 0.08,
                    ),
                    value: (_stage + 1) / 3,
                    minHeight: 3,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              Expanded(
                child: switch (_stage) {
                  0 => _ingredientsStep(context),
                  1 => _preferencesStep(context),
                  _ => _resultsStep(context),
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                child: _stage == 2
                    ? OutlinedButton.icon(
                        key: const ValueKey('edit-pantry'),
                        onPressed: () => _goTo(0),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text(
                          'Malzemeleri düzenle',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ElevatedButton(
                        key: const ValueKey('pantry-continue'),
                        onPressed: _available.isEmpty
                            ? null
                            : () => _goTo(_stage + 1),
                        child: Text(
                          _stage == 0 ? 'Devam et' : 'Tarifleri göster',
                          textAlign: TextAlign.center,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ingredientsStep(BuildContext context) {
    final theme = Theme.of(context);
    final ingredients = searchPantryIngredients(_search.text);
    return CustomScrollView(
      key: const PageStorageKey('pantry-ingredients'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Elinde neler var?',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Malzemelerini seç, birlikte yapabileceklerini bulalım.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                LiquidGlassSurface(
                  borderRadius: 18,
                  showShadow: false,
                  child: TextField(
                    key: const ValueKey('pantry-search'),
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Malzeme ara',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Malzeme aramasını temizle',
                              onPressed: () => setState(_search.clear),
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                if (_available.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_available.length} malzeme seçildi',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(_available.clear),
                        child: const Text('Temizle'),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final id in _available)
                        LiquidGlassChipSurface(
                          selected: true,
                          child: InputChip(
                            label: Text(pantryIngredients[id]!.label),
                            onDeleted: () =>
                                setState(() => _available.remove(id)),
                            deleteButtonTooltipMessage:
                                '${pantryIngredients[id]!.label} çıkar',
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Yağ, tuz ve baharatlar dahil, evde bulunanları seç. '
                  'Miktarları tarifte ayrıca kontrol edebilirsin.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        if (ingredients.isEmpty)
          const SliverPadding(
            padding: EdgeInsets.all(24),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Bu isimle malzeme bulunamadı. Farklı bir malzeme adı dene.',
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            sliver: SliverList.builder(
              itemCount: ingredients.length,
              itemBuilder: (context, index) {
                final id = ingredients[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LiquidGlassSurface(
                    borderRadius: 18,
                    showShadow: false,
                    tint: _available.contains(id)
                        ? theme.colorScheme.primary
                        : null,
                    child: CheckboxListTile(
                      key: ValueKey('pantry-$id'),
                      value: _available.contains(id),
                      title: Text(pantryIngredients[id]!.label),
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (selected) => setState(() {
                        selected == true
                            ? _available.add(id)
                            : _available.remove(id);
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _preferencesStep(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      key: const PageStorageKey('pantry-preferences'),
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Nasıl bir tarif olsun?',
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tercihlerini belirle, sana uyan tarifleri öne çıkaralım.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        ChoiceChipGroup<MealType?>(
          label: 'Hangi öğün için?',
          options: [
            (null, 'Tüm öğünler'),
            for (final meal in MealType.values) (meal, _mealNames[meal]!),
          ],
          selected: _meal,
          onSelected: (meal) => setState(() => _meal = meal),
        ),
        ChoiceChipGroup<int?>(
          label: 'En fazla kaç dakika?',
          options: const [
            (null, 'Sınır yok'),
            (15, '15 dk'),
            (30, '30 dk'),
            (45, '45 dk'),
            (60, '60 dk'),
          ],
          selected: _maxMinutes,
          onSelected: (minutes) => setState(() => _maxMinutes = minutes),
        ),
        Text('Kullanabildiğin ekipmanlar', style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        Text(
          'Seçmezsen ekipman filtresi uygulanmaz.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in RecipeEquipment.values)
              LiquidGlassChipSurface(
                selected: _equipment.contains(item),
                child: FilterChip(
                  label: Text(item.label),
                  selected: _equipment.contains(item),
                  onSelected: (selected) => setState(() {
                    selected ? _equipment.add(item) : _equipment.remove(item);
                  }),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _profileNotice(context),
      ],
    );
  }

  Widget _profileNotice(BuildContext context) {
    final profile = context.watch<AppState>().allergies;
    final theme = Theme.of(context);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.person_outline, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Profilindeki bilgiler',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            profile.allergens.isEmpty
                ? 'Bildirilen bir alerjen seçimin yok.'
                : 'Tariflerde listelenen ${profile.allergens.map((a) => a.label).join(', ')} '
                      'içerikleriyle eşleşenler önerilerden çıkarılır.',
          ),
          if (profile.otherNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Diğer alerji notun otomatik eşleştirilmez. '
              'Bu notu malzemelerle ayrıca karşılaştır.',
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Ürün etiketlerini ve tarifteki malzemeleri ayrıca kontrol et. '
            'Markaya göre değişen içerikler bu eşleşmeye dahil değildir.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _resultsStep(BuildContext context) => DaySummaryBuilder(
    day: widget.day,
    builder: (context, summary) => _results(context, summary.kcal),
  );
  Widget _results(BuildContext context, int consumed) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final remaining = (state.user.calorieGoal - consumed).clamp(0, 99999);
    final matches = recommendRecipes(
      recipes: MockData.recipes,
      available: _available,
      preferences: RecipeRecommendationPreferences(
        meal: _meal,
        maxMinutes: _maxMinutes,
        equipment: _equipment,
      ),
      avoidAllergens: state.allergies.allergens,
      remainingKcal: remaining,
    );
    final complete = matches.where((match) => match.complete).toList();
    final partial = matches.where((match) => !match.complete).toList();
    return ListView(
      key: const PageStorageKey('pantry-results'),
      padding: const EdgeInsets.all(24),
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${matches.length} tarif bulduk',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                '${_available.length} malzeme · ${_meal == null ? 'Tüm öğünler' : _mealNames[_meal]}'
                '${_maxMinutes == null ? '' : ' · En fazla $_maxMinutes dk'}',
              ),
              const SizedBox(height: 8),
              Text(
                'Eşleşme malzeme adına göredir; miktarları tarifte kontrol et. '
                'Besin değerleri bir porsiyon içindir.',
                style: theme.textTheme.bodySmall,
              ),
              TextButton.icon(
                onPressed: () => _goTo(1),
                icon: const Icon(Icons.tune),
                label: const Text('Tercihleri değiştir'),
              ),
            ],
          ),
        ),
        if (matches.isEmpty) ...[
          const SizedBox(height: 24),
          Icon(Icons.manage_search, size: 48, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            'Bu tercihlerle tarif bulamadık',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Başka malzemeler ekleyebilir veya süre, öğün ve ekipman '
            'tercihlerini değiştirebilirsin.',
            textAlign: TextAlign.center,
          ),
        ],
        if (complete.isNotEmpty) ...[
          _groupTitle(context, 'Malzemeleri tamam', complete.length),
          for (final match in complete) _matchCard(context, match),
        ],
        if (partial.isNotEmpty) ...[
          _groupTitle(context, 'Az malzemesi eksik', partial.length),
          Text(
            'En fazla 3 malzemesi eksik olan tarifler. '
            'Eksiklerin tamamı kartta listelenir.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          for (final match in partial) _matchCard(context, match),
        ],
        const SizedBox(height: 16),
        _profileNotice(context),
      ],
    );
  }

  Widget _groupTitle(BuildContext context, String title, int count) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Text(
      '$title ($count)',
      style: Theme.of(context).textTheme.titleLarge,
    ),
  );

  Widget _matchCard(BuildContext context, RecipeMatch match) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final recipe = match.recipe;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SectionCard(
        padding: EdgeInsets.zero,
        onTap: () => Navigator.of(context).push(
          AppRoutes.pushRecipeDetail(
            recipe,
            day: widget.day,
            initialMeal: _meal,
            selectPortionBeforeLogging: true,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: SizedBox(
                height: 140,
                child: RecipePhoto(recipe: recipe, cacheWidth: 700),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          recipe.title,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: state.isFavoriteRecipe(recipe)
                            ? 'Favorilerden çıkar'
                            : 'Favorilere ekle',
                        onPressed: () => state.toggleFavoriteRecipe(recipe),
                        icon: Icon(
                          state.isFavoriteRecipe(recipe)
                              ? Icons.favorite
                              : Icons.favorite_border,
                        ),
                        color: theme.colorScheme.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${recipe.minutes} dk · ${recipe.calories} kcal / porsiyon',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Protein ${recipe.proteinG.round()} g · '
                    'Karbonhidrat ${recipe.carbsG.round()} g · Yağ ${recipe.fatG.round()} g',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    match.complete
                        ? 'Listelenen malzemelerin tamamı sende'
                        : 'Eksik: ${match.missing.map((id) => pantryIngredients[id]!.label).join(', ')}',
                    key: ValueKey('missing-${recipe.title}'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: match.complete ? theme.colorScheme.primary : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tarifi incele',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const Icon(Icons.arrow_forward_rounded, size: 20),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
