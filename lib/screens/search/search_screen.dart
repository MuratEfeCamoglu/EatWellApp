import '../../theme/app_theme.dart';
import '../../data/food_measure.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/app_state.dart';
import '../../data/barcode_history.dart';
import '../../data/custom_food.dart';
import '../../data/food_recognition.dart';
import '../../data/food_search.dart';
import '../../data/models.dart';
import '../../data/mock_data.dart';
import '../../router.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/food_image.dart';
import '../../widgets/glass_notice.dart';
import '../../widgets/liquid_glass_dialog.dart';
import '../../widgets/liquid_glass_surface.dart';
import 'meal_tray.dart';

const _mealLabels = {
  MealType.breakfast: 'Kahvaltı',
  MealType.lunch: 'Öğle yemeği',
  MealType.dinner: 'Akşam yemeği',
  MealType.snack: 'Ara öğün',
};

const _mealAddLabels = {
  MealType.breakfast: 'Kahvaltıya ekle',
  MealType.lunch: 'Öğle yemeğine ekle',
  MealType.dinner: 'Akşam yemeğine ekle',
  MealType.snack: 'Ara öğüne ekle',
};

/// Picks a sensible default meal to add to based on the current time of
/// day, so the target isn't always hardcoded to lunch.
MealType defaultMealForNow() {
  final hour = DateTime.now().hour;
  if (hour < 11) return MealType.breakfast;
  if (hour < 16) return MealType.lunch;
  if (hour < 21) return MealType.dinner;
  return MealType.snack;
}

/// Ports project/Search.dc.html (default/browse state) and
/// project/SearchEmpty.dc.html (no-results state). Filters
/// [MockData.searchResults] and the user's own foods locally as the user
/// types (own foods listed first); tapping a result pushes
/// [AppRoutes.pushFoodDetail].
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.day, this.initialMeal});

  /// The meal this search should add into; defaults to whichever meal fits
  /// the current time of day when not provided (e.g. entering via the
  /// floating "+" button rather than a specific meal card).
  final DateTime? day;
  final MealType? initialMeal;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';
  late MealType _meal = widget.initialMeal ?? defaultMealForNow();

  /// Selected category filter; null shows every category as sections.
  FoodCategory? _category;

  static const _popularChipsByMeal = {
    MealType.breakfast: ['Simit', 'Menemen', 'Peynir', 'Bal'],
    MealType.lunch: ['Mercimek çorbası', 'Pilav', 'Tavuk sote', 'Mantı'],
    MealType.dinner: ['Karnıyarık', 'Izgara köfte', 'Somon', 'Lahmacun'],
    MealType.snack: ['Yoğurt', 'Kuru kayısı', 'Kaşar peyniri', 'Çoban salata'],
  };

  List<String> get _popularChips => _popularChipsByMeal[_meal]!;

  // Cosmetic per-row background/foreground tint (design uses distinct food
  // illustrations per row; we cycle through theme-aware color pairs while
  // the icon itself now comes from the food, not the cycle).
  List<({Color bg, Color fg})> _rowTints(BuildContext context) {
    final colors = context.dengeColors;
    return [
      (bg: colors.streakContainer, fg: colors.streak),
      (bg: colors.waterContainer, fg: colors.water),
      (bg: colors.trackBackground, fg: colors.protein),
      (bg: colors.streakContainer, fg: colors.carbs),
    ];
  }

  /// Categories that have at least one catalog food for [_meal] (only
  /// foods that make sense for it — searching while adding to "Kahvaltı"
  /// shouldn't surface dinner-only dishes) or one own food, in display
  /// order.
  List<FoodCategory> _availableCategories(List<CustomFood> custom) {
    final present = {
      for (final f in MockData.searchResults)
        if (f.meals.contains(_meal)) f.category,
      for (final c in custom) c.category,
    };
    return FoodCategory.values.where(present.contains).toList();
  }

  /// The user's own foods (under a "Kendi yiyeceklerin" header) followed by
  /// catalog [foods] grouped under their category headers. Each entry is a
  /// section header ([_Section]), a [CustomFood] or a [FoodItem] row.
  List<Object> _grouped(List<CustomFood> custom, List<FoodItem> foods) {
    final entries = <Object>[
      if (custom.isNotEmpty) ...[
        _Section(Icons.person_rounded, 'Kendi yiyeceklerin', custom.length),
        ...custom,
      ],
    ];
    for (final category in FoodCategory.values) {
      final inCategory = foods.where((f) => f.category == category);
      if (inCategory.isEmpty) continue;
      entries
        ..add(_Section(category.icon, category.label, inCategory.length))
        ..addAll(inCategory);
    }
    return entries;
  }

  void _setQuery(String value) => setState(() => _query = value);

  void _pickChip(String chip) {
    _controller.text = chip;
    _controller.selection = TextSelection.collapsed(offset: chip.length);
    _setQuery(chip);
  }

  void _addOwnFood() {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      AppRoutes.pushCustomFood(
        initialName: _query.trim(),
        day: widget.day,
        initialMeal: _meal,
      ),
    );
  }

  void _openRecipes() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      AppRoutes.pushRecipeRecommendations(
        day: widget.day,
        initialMeal: _meal,
        initialQuery: _query.trim(),
      ),
    );
  }

  Future<void> _chooseMeal() async {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final selected = await showLiquidGlassBottomSheet<MealType>(
      context: context,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final meal in MealType.values)
            ListTile(
              title: Text(_mealLabels[meal]!),
              selected: meal == _meal,
              trailing: meal == _meal ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(sheet, meal),
            ),
        ],
      ),
    );
    if (!mounted || selected == null || selected == _meal) return;
    setState(() {
      _meal = selected;
      _category = null;
    });
  }

  Future<void> _recognizeFromPhoto() async {
    FocusScope.of(context).unfocus();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    if (prefs.getBool('foodPhotoTipSeen') != true) {
      final confirmed = await showLiquidGlassBottomSheet<bool>(
        context: context,
        builder: (sheet) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.camera_alt_outlined, size: 34),
              const SizedBox(height: 12),
              Text(
                'Fotoğrafla yiyecek tanı',
                style: Theme.of(sheet).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              const Text(
                'Tek bir yiyeceği iyi ışıkta, yakından çek. Örneğin bir yumurta veya dilim ekmek. Önerilerden yiyeceği seçip porsiyonu kendin belirleyebilirsin.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.pop(sheet, true),
                icon: const Icon(Icons.camera_alt_rounded),
                label: const Text('Fotoğraf çek'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || confirmed != true) return;
      unawaited(prefs.setBool('foodPhotoTipSeen', true));
    }
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const PopScope(
        canPop: false,
        child: LiquidGlassDialog(
          maxWidth: 100,
          child: SizedBox.square(
            dimension: 40,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ),
      ),
    );

    final result = await recognizeFoodPhoto(meal: _meal);

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(); // close loading dialog

    if (result.cancelled) return;

    if (result.error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(glassNotice(error: true, content: Text(result.error!)));
      return;
    }

    if (result.candidates.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          glassNotice(
            error: true,
            content: Text(
              'Fotoğraftan ne olduğunu anlayamadık. Elle aramayı dene.',
            ),
          ),
        );
      return;
    }

    if (!mounted) return;
    await showLiquidGlassBottomSheet<void>(
      context: context,
      builder: (context) => _PhotoMatchSheet(
        candidates: result.candidates,
        onPick: (food) {
          Navigator.of(context).pop();
          Navigator.of(this.context).push(
            AppRoutes.pushFoodDetail(
              food,
              day: widget.day,
              initialMeal: _meal,
              source: FoodLogSource.photo,
            ),
          );
        },
      ),
    );
  }

  Future<bool> _quickAdd(
    FoodItem food, {
    CustomFood? custom,
    RecentProduct? recent,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final meal = _meal;
    final state = context.read<AppState>();
    late final FoodLogEntry saved;
    try {
      saved = await state.addFoodToMeal(
        meal,
        food,
        recent?.amount ?? 1,
        day: widget.day,
        source:
            recent?.source ??
            (custom == null ? FoodLogSource.catalog : FoodLogSource.custom),
        sourceRef: recent?.sourceRef ?? custom?.id,
      );
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          glassNotice(
            error: true,
            content: Text('Yiyecek kaydedilemedi, lütfen tekrar dene.'),
          ),
        );
      return false;
    }
    showFoodAdded(messenger, state, saved);
    return true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    final state = context.watch<AppState>();
    final custom = state.customFoods;
    final favorites = state.favoriteFoods;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final results = searchFoods(
      catalog: MockData.searchResults,
      custom: custom,
      query: _query,
      meal: _meal,
      category: _category,
    );
    final entries = _grouped(results.custom, results.catalog);
    final q = foldForSearch(_query.trim());
    final recent = context
        .read<AppState>()
        .recentProducts
        .where(
          (p) =>
              _category == null &&
              (q.isEmpty ||
                  p.code.contains(q) ||
                  foldForSearch('${p.food.name} ${p.food.brand}').contains(q)),
        )
        .toList();
    if (recent.isNotEmpty) entries.insert(0, recent);
    final categories = _availableCategories(custom);

    final tray = MealTray(
      day: widget.day,
      meal: _meal,
      title: _mealLabels[_meal]!,
    );
    final compact =
        MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom <
        480;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: tray,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Changing the meal keeps the search text and resets the category.
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.pageInset(context),
                compact ? 0 : 12,
                AppSpacing.pageInset(context),
                0,
              ),
              child: Row(
                children: [
                  AppBackButton(),
                  Expanded(
                    child: Center(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: _chooseMeal,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  widget.day == null
                                      ? _mealAddLabels[_meal]!
                                      : '${widget.day!.day}.${widget.day!.month} · ${_mealAddLabels[_meal]}',
                                  textAlign: TextAlign.center,
                                  maxLines: compact ? 1 : 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: theme.colorScheme.onSurface,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (compact)
                    LiquidGlassSurface(
                      showShadow: false,
                      tint: theme.colorScheme.primary,
                      child: IconButton(
                        key: const ValueKey('find-recipes-from-ingredients'),
                        tooltip: 'Malzemelerimle tarif bul',
                        onPressed: _openRecipes,
                        icon: const Icon(Icons.auto_awesome_rounded),
                      ),
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
            // Search field + barcode + photo-recognition buttons.
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.pageInset(context),
                compact ? 4 : AppSpacing.sectionGap(context),
                AppSpacing.pageInset(context),
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: LiquidGlassSurface(
                      borderRadius: 18,
                      child: TextField(
                        controller: _controller,
                        onChanged: _setQuery,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Yiyecek veya marka ara',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  tooltip: 'Aramayı temizle',
                                  onPressed: () {
                                    _controller.clear();
                                    _setQuery('');
                                  },
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SquareIconButton(
                    icon: Icons.qr_code_scanner_rounded,
                    filled: true,
                    tooltip: 'Barkod tara',
                    onTap: () => Navigator.of(context).push(
                      AppRoutes.pushBarcode(
                        day: widget.day,
                        initialMeal: _meal,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SquareIconButton(
                    icon: Icons.camera_alt_rounded,
                    filled: false,
                    tooltip: 'Fotoğrafla tanı',
                    onTap: _recognizeFromPhoto,
                  ),
                ],
              ),
            ),
            if (!compact)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.pageInset(context),
                  10,
                  AppSpacing.pageInset(context),
                  2,
                ),
                child: LiquidGlassSurface(
                  borderRadius: 20,
                  showShadow: false,
                  tint: theme.colorScheme.primary,
                  child: InkWell(
                    key: const ValueKey('find-recipes-from-ingredients'),
                    onTap: _openRecipes,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 19,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Malzemelerimle tarif bul',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge,
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (!keyboardOpen && !compact) ...[
              // Popular suggestion chips.
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.pageInset(context),
                  16,
                  AppSpacing.pageInset(context),
                  0,
                ),
                child: Row(
                  children: [
                    Text(
                      'Popüler',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _popularChips.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, i) {
                            final chip = _popularChips[i];
                            return OutlinedButton(
                              onPressed: () => _pickChip(chip),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                side: BorderSide(color: colors.divider),
                                textStyle: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: Text(chip),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Category filter chips.
              SizedBox(
                height: 56,
                child: ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.pageInset(context),
                    12,
                    AppSpacing.pageInset(context),
                    4,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length + (favorites.isEmpty ? 1 : 2),
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    if (i == 1 && favorites.isNotEmpty) {
                      return _CategoryChip(
                        label: 'Favoriler',
                        icon: Icons.favorite_rounded,
                        selected: false,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          showLiquidGlassBottomSheet<void>(
                            context: context,
                            builder: (sheet) => Column(
                              children: [
                                Text(
                                  'Favori yiyecekler',
                                  style: theme.textTheme.titleMedium,
                                ),
                                for (final item in favorites)
                                  ListTile(
                                    leading: FoodImage(
                                      food: item.food,
                                      size: 44,
                                      radius: 12,
                                      bg: colors.trackBackground,
                                      fg: theme.colorScheme.primary,
                                    ),
                                    title: Text(item.food.name),
                                    subtitle: Text(
                                      [
                                        if (item.food.brand.isNotEmpty)
                                          item.food.brand,
                                        item.food.servingLabel,
                                      ].join(' · '),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                    ),
                                    onTap: () {
                                      Navigator.pop(sheet);
                                      Navigator.of(context).push(
                                        AppRoutes.pushFoodDetail(
                                          item.food,
                                          day: widget.day,
                                          initialMeal: _meal,
                                          source: item.source,
                                          sourceRef: item.sourceRef,
                                        ),
                                      );
                                    },
                                  ),
                                const SizedBox(height: 12),
                              ],
                            ),
                          );
                        },
                      );
                    }
                    final category = i == 0
                        ? null
                        : categories[i - (favorites.isEmpty ? 1 : 2)];
                    return _CategoryChip(
                      label: category?.label ?? 'Tümü',
                      icon: category?.icon ?? Icons.apps_rounded,
                      selected: _category == category,
                      onTap: () => setState(() => _category = category),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 4),
            Expanded(
              child: entries.isEmpty
                  ? _SearchEmptyState(
                      query: _query,
                      onScanBarcode: () => Navigator.of(context).push(
                        AppRoutes.pushBarcode(
                          day: widget.day,
                          initialMeal: _meal,
                        ),
                      ),
                      onAddOwn: _addOwnFood,
                    )
                  : ListView.builder(
                      key: const ValueKey('food-search-results'),
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.pageInset(context),
                        0,
                        AppSpacing.pageInset(context),
                        88,
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: entries.length,
                      itemBuilder: (context, i) {
                        final entry = entries[i];
                        if (entry is List<RecentProduct>) {
                          return _RecentBarcodes(
                            items: entry,
                            meal: _meal,
                            day: widget.day,
                            repeat: (item) =>
                                _quickAdd(item.food, recent: item),
                          );
                        }
                        if (entry is _Section) {
                          return _CategoryHeader(
                            icon: entry.icon,
                            label: entry.label,
                            count: entry.count,
                            first: i == 0,
                          );
                        }
                        final tint = _rowTints(context)[i % 4];
                        if (entry is CustomFood) {
                          final food = entry.asFoodItem;
                          return _FoodRow(
                            food: food,
                            bg: tint.bg,
                            fg: tint.fg,
                            onTap: () => Navigator.of(context).push(
                              AppRoutes.pushFoodDetail(
                                food,
                                day: widget.day,
                                initialMeal: _meal,
                                source: FoodLogSource.custom,
                                sourceRef: entry.id,
                              ),
                            ),
                            // Long-press edits or deletes an own food.
                            onLongPress: () => Navigator.of(
                              context,
                            ).push(AppRoutes.pushCustomFood(existing: entry)),
                            onQuickAdd: () => _quickAdd(food, custom: entry),
                          );
                        }
                        final food = entry as FoodItem;
                        return _FoodRow(
                          food: food,
                          estimatedNutrition: food.nutritionSourceId == null,
                          bg: tint.bg,
                          fg: tint.fg,
                          onTap: () => Navigator.of(context).push(
                            AppRoutes.pushFoodDetail(
                              food,
                              day: widget.day,
                              initialMeal: _meal,
                            ),
                          ),
                          onQuickAdd: () => _quickAdd(food),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.filled,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final bool filled;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip ?? '',
      child: LiquidGlassSurface(
        borderRadius: 16,
        tint: filled ? scheme.primary : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            width: 56,
            height: 56,
            child: Icon(
              icon,
              color: filled ? scheme.onPrimaryContainer : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return LiquidGlassSurface(
      borderRadius: 100,
      tint: selected ? Theme.of(context).colorScheme.primary : null,
      droplet: selected,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A section header entry in the result list.
class _Section {
  const _Section(this.icon, this.label, this.count);
  final IconData icon;
  final String label;
  final int count;
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({
    required this.icon,
    required this.label,
    required this.count,
    required this.first,
  });

  final IconData icon;
  final String label;
  final int count;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    return Padding(
      padding: EdgeInsets.only(top: first ? 4 : 20, bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: colors.trackBackground,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodRow extends StatelessWidget {
  const _FoodRow({
    required this.food,
    required this.bg,
    required this.fg,
    required this.onTap,
    required this.onQuickAdd,
    this.onLongPress,
    this.estimatedNutrition = false,
  });

  final FoodItem food;
  final bool estimatedNutrition;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  final Future<bool> Function() onQuickAdd;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    return Column(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    onLongPress: onLongPress,
                    child: Row(
                      children: [
                        FoodImage(
                          food: food,
                          size: 52,
                          radius: 14,
                          bg: bg,
                          fg: fg,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                food.name,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text.rich(
                                TextSpan(
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontSize: 14,
                                  ),
                                  children: [
                                    TextSpan(text: '${food.servingLabel} · '),
                                    TextSpan(
                                      text: '${food.caloriesPer100g} kcal',
                                      style: TextStyle(
                                        color: theme.colorScheme.onSurface,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (estimatedNutrition)
                                      const TextSpan(text: ' · Tahmini'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _QuickButton(
                key: ValueKey((food.name, food.brand, food.servingLabel)),
                add: onQuickAdd,
                label: food.name,
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.divider),
      ],
    );
  }
}

class _SearchEmptyState extends StatelessWidget {
  const _SearchEmptyState({
    required this.query,
    required this.onScanBarcode,
    required this.onAddOwn,
  });

  final String query;
  final VoidCallback onScanBarcode;
  final VoidCallback onAddOwn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.pageInset(context),
        24,
        AppSpacing.pageInset(context),
        24,
      ),
      child: Column(
        children: [
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              color: colors.streakContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.search_off_rounded,
              size: 64,
              color: colors.streak,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Sonuç bulunamadı',
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 24,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '"$query" için eşleşen bir yiyecek bulamadık. Yazımı kontrol et ya da daha genel bir kelime dene.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: onAddOwn,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Yiyeceği kendin ekle'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onScanBarcode,
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Barkodu tara'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              side: BorderSide.none,
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet shown after on-device photo recognition — the model isn't
/// food-specific, so this always asks the user to confirm rather than
/// silently trusting the best guess.
class _PhotoMatchSheet extends StatelessWidget {
  const _PhotoMatchSheet({required this.candidates, required this.onPick});

  final List<FoodItem> candidates;
  final ValueChanged<FoodItem> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.pageInset(context),
          16,
          AppSpacing.pageInset(context),
          24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bu mu?',
              style: theme.textTheme.titleLarge?.copyWith(fontSize: 22),
            ),
            const SizedBox(height: 4),
            Text(
              'Fotoğraftan tahmin ettik, doğrusuna dokun.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            for (final food in candidates) ...[
              LiquidGlassSurface(
                borderRadius: 14,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onPick(food),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.divider),
                    ),
                    child: Row(
                      children: [
                        FoodImage(
                          food: food,
                          size: 44,
                          radius: 12,
                          bg: colors.trackBackground,
                          fg: theme.colorScheme.onSurface,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                food.name,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${food.servingLabel} · ${food.caloriesPer100g} kcal'
                                '${food.nutritionSourceId == null ? ' · Tahmini' : ''}',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: theme.colorScheme.onSurface,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Hiçbiri, elle ara'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickButton extends StatefulWidget {
  const _QuickButton({super.key, required this.add, required this.label});
  final Future<bool> Function() add;
  final String label;
  @override
  State<_QuickButton> createState() => _QuickButtonState();
}

class _QuickButtonState extends State<_QuickButton> {
  Timer? reset;
  bool checked = false;
  bool pending = false;
  Future<void> tap() async {
    if (pending) return;
    pending = true;
    try {
      if (!await widget.add() || !mounted) return;
    } finally {
      pending = false;
    }
    reset?.cancel();
    setState(() => checked = true);
    reset = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => checked = false);
    });
  }

  @override
  void dispose() {
    reset?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassSurface(
      tint: scheme.primary,
      borderRadius: 100,
      child: IconButton(
        tooltip: '${widget.label} ekle',
        onPressed: tap,
        icon: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          child: Icon(
            checked ? Icons.check_rounded : Icons.add_rounded,
            key: ValueKey(checked),
            color: scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

class _RecentBarcodes extends StatelessWidget {
  const _RecentBarcodes({
    required this.items,
    required this.meal,
    this.day,
    required this.repeat,
  });
  final Future<bool> Function(RecentProduct) repeat;
  final DateTime? day;
  final List<RecentProduct> items;
  final MealType meal;

  Future<void> _forget(BuildContext context, RecentProduct item) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AppState>().removeRecentProduct(item.code);
      if (messenger.mounted) {
        messenger
          ..removeCurrentSnackBar()
          ..showSnackBar(
            glassNotice(
              content: Text('${item.food.name} geçmişten kaldırıldı'),
            ),
          );
      }
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          glassNotice(
            error: true,
            content: const Text('Geçmiş güncellenemedi.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                color: theme.colorScheme.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Son eklenenler',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Icon(
                Icons.qr_code_scanner_rounded,
                color: theme.colorScheme.onSurfaceVariant,
                size: 18,
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: LiquidGlassSurface(
                    borderRadius: 20,
                    showShadow: false,
                    tint: theme.colorScheme.primary,
                    child: InkWell(
                      key: ValueKey('recent-${item.code}'),
                      onTap: () => Navigator.of(context).push(
                        AppRoutes.pushFoodDetail(
                          item.food,
                          initialMeal: meal,
                          day: day,
                          initialAmount: item.amount,
                          source: item.customId == null
                              ? FoodLogSource.barcode
                              : FoodLogSource.custom,
                          sourceRef: item.customId ?? item.code,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 14,
                          top: 8,
                          bottom: 8,
                        ),
                        child: Row(
                          children: [
                            FoodImage(
                              food: item.food,
                              size: 42,
                              radius: 12,
                              bg: theme.colorScheme.surface,
                              fg: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 122,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.food.name,
                                    style: theme.textTheme.titleSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    [
                                      servingText(
                                        item.food.servingLabel,
                                        item.amount,
                                      ),
                                      if (item.food.brand.isNotEmpty)
                                        item.food.brand,
                                    ].join(' · '),
                                    style: theme.textTheme.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            _QuickButton(
                              key: ValueKey('repeat-${item.code}'),
                              label:
                                  '${item.food.name} ${servingText(item.food.servingLabel, item.amount)}',
                              add: () => repeat(item),
                            ),
                            IconButton(
                              tooltip: '${item.food.name} geçmişten kaldır',
                              onPressed: () => _forget(context, item),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
