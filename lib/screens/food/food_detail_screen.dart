import '../../theme/app_theme.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../data/barcode_history.dart';
import '../../data/mock_data.dart';
import '../../data/product_lookup.dart';
import '../../widgets/glass_choice_bar.dart';
import '../../data/models.dart';
import '../../data/food_measure.dart';
import '../../widgets/portion_picker.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/food_image.dart';
import '../../widgets/glass_notice.dart';
import '../../widgets/liquid_glass_surface.dart';
import '../../widgets/section_card.dart';
import '../search/search_screen.dart' show defaultMealForNow;

/// Amounts stay relative to the food's stored serving across unit changes.
class FoodDetailScreen extends StatefulWidget {
  const FoodDetailScreen({
    super.key,
    required this.food,
    this.initialAmount = 1,
    this.day,
    this.initialMeal,
    this.source = FoodLogSource.catalog,
    this.sourceRef,
    this.editing,
  });

  /// When set, the screen edits this diary entry (same serving stepper and
  /// meal chips) instead of adding a new one.
  final FoodLogEntry? editing;

  final FoodItem food;

  /// Recorded on the diary entry (e.g. barcode + the scanned number).
  final FoodLogSource source;
  final String? sourceRef;

  /// The meal to add to; defaults to whichever meal fits the current time
  /// of day when this screen is opened without a specific target (e.g. a
  /// standalone search).
  final double initialAmount;
  final DateTime? day;
  final MealType? initialMeal;

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

const _mealOrder = [
  MealType.breakfast,
  MealType.lunch,
  MealType.dinner,
  MealType.snack,
];
const _mealLabels = {
  MealType.breakfast: 'Kahvaltı',
  MealType.lunch: 'Öğle',
  MealType.dinner: 'Akşam',
  MealType.snack: 'Ara öğün',
};
const _mealCtas = {
  MealType.breakfast: 'Kahvaltıya ekle',
  MealType.lunch: 'Öğle yemeğine ekle',
  MealType.dinner: 'Akşam yemeğine ekle',
  MealType.snack: 'Ara öğüne ekle',
};

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  late double _amount = widget.editing?.amount ?? widget.initialAmount;
  late MealType _meal =
      widget.editing?.meal ?? widget.initialMeal ?? defaultMealForNow();
  bool _saving = false;
  bool _favoriting = false;
  FoodLogSource get _source => widget.editing?.source ?? widget.source;
  String? get _ref => widget.editing?.sourceRef ?? widget.sourceRef;
  String? _photo;
  @override
  void initState() {
    super.initState();
    final entry = widget.editing;
    final food = entry == null
        ? widget.food
        : context.read<AppState>().entryFoodBasis(entry) ?? widget.food;
    _photo = food.imageUrl;
    // Products saved before image URLs were included still work offline.
    if (_source == FoodLogSource.barcode && _photo == null && _ref != null) {
      _loadLegacyPhoto(_ref!, food);
    }
  }

  Future<void> _loadLegacyPhoto(String code, FoodItem food) async {
    try {
      final result = await lookupBarcode(code);
      if (mounted &&
          result is ProductFound &&
          result.food.name == food.name &&
          result.food.imageUrl != null) {
        setState(() => _photo = result.food.imageUrl);
      }
    } catch (_) {
      // A picture must never block a local portion edit.
    }
  }

  FoodItem _withPhoto(FoodItem food) =>
      _photo == null || _photo == food.imageUrl
      ? food
      : food.withImage(_photo!);

  Future<void> _toggleFavorite(RecentProduct item) async {
    if (_favoriting) return;
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    _favoriting = true;
    try {
      if (_source == FoodLogSource.recipe) {
        state.toggleFavoriteRecipeTitle(item.food.name);
      } else {
        await state.toggleFavoriteFood(item);
      }
      if (!mounted) return;
      final active = _source == FoodLogSource.recipe
          ? state.favoriteRecipes.contains(item.food.name)
          : state.isFavoriteFood(item);
      messenger
        ..removeCurrentSnackBar()
        ..showSnackBar(
          glassNotice(
            content: Text(
              active ? 'Favorilere eklendi' : 'Favorilerden çıkarıldı',
            ),
          ),
        );
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          glassNotice(
            error: true,
            content: const Text('Favoriler güncellenemedi.'),
          ),
        );
      }
    } finally {
      _favoriting = false;
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final editing = widget.editing;
      if (editing == null) {
        await _add();
      } else {
        await _save(editing);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _fmt1(double x) {
    final rounded = (x * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) return rounded.toInt().toString();
    return rounded.toStringAsFixed(1).replaceAll('.', ',');
  }

  Future<void> _add() async {
    final food = _withPhoto(widget.food);
    final meal = _meal;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final state = context.read<AppState>();
    late final FoodLogEntry saved;
    try {
      saved = await state.addFoodToMeal(
        meal,
        food,
        _amount,
        day: widget.day,
        source: widget.source,
        sourceRef: widget.sourceRef,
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
      return;
    }
    showFoodAdded(messenger, state, saved);
    if (mounted) navigator.pop();
  }

  Future<void> _save(FoodLogEntry editing) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await context.read<AppState>().updateEntry(
        editing.id,
        original: editing,
        amount: _amount,
        meal: _meal,
      );
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          glassNotice(
            error: true,
            content: Text('Değişiklik kaydedilemedi, lütfen tekrar dene.'),
          ),
        );
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        glassNotice(content: Text('${editing.foodName} güncellendi')),
      );
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenInset = theme.brightness == Brightness.dark
        ? AppSpacing.pageInset(context)
        : 18.0;
    final scheme = theme.colorScheme;
    final colors = context.dengeColors;
    final editing = widget.editing;
    final basis = editing == null
        ? null
        : context.read<AppState>().entryFoodBasis(editing);
    final food = _withPhoto(basis ?? widget.food);
    final estimatedNutrition =
        editing == null &&
        _source == FoodLogSource.catalog &&
        food.nutritionSourceId == null;
    final state = context.watch<AppState>();
    final item = RecentProduct(
      _source == FoodLogSource.barcode ? _ref ?? '' : '',
      food,
      customId: _source == FoodLogSource.custom ? _ref : null,
    );
    final retiredBarcode =
        _source == FoodLogSource.barcode &&
        MockData.isRetiredBarcodeSample(item.code, food);
    final favorite = _source == FoodLogSource.recipe
        ? state.favoriteRecipes.contains(food.name)
        : state.isFavoriteFood(item);

    // An edited entry scales from its own stored totals (exactly what the
    // database does on save), not from the rounded per-serving value.
    final edited = editing?.withAmount(_amount);
    final kcal = basis == null && edited != null
        ? edited.kcal
        : food.kcalFor(_amount);
    final protein = edited?.proteinG ?? food.proteinG * _amount;
    final carbs = edited?.carbsG ?? food.carbsG * _amount;
    final fat = edited?.fatG ?? food.fatG * _amount;

    final proteinKcal = protein * 4;
    final carbsKcal = carbs * 4;
    final fatKcal = fat * 9;
    final totalMacroKcal = proteinKcal + carbsKcal + fatKcal;

    String pct(double v) =>
        totalMacroKcal <= 0 ? '%0' : '%${(v / totalMacroKcal * 100).round()}';

    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(screenInset, 6, screenInset, 10),
          child: LiquidGlassSurface(
            droplet: true,
            tint: scheme.primary,
            pressScale: 0.98,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(60),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: const [0, 0.22, 0.68, 1],
                  colors: [
                    Color.lerp(scheme.primary, Colors.white, 0.20)!,
                    scheme.primary.withValues(alpha: 0.94),
                    Color.lerp(scheme.primary, Colors.black, 0.1)!,
                    scheme.primary.withValues(alpha: 0.84),
                  ],
                ),
              ),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  foregroundColor: scheme.onPrimary,
                ),
                onPressed: _saving ? null : _submit,
                icon: Icon(
                  editing == null ? Icons.add_rounded : Icons.check_rounded,
                ),
                label: Text(
                  editing == null
                      ? '${_mealCtas[_meal]} · $kcal kcal'
                      : 'Kaydet · $kcal kcal',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Nunito',
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                children: [
                  const AppBackButton(),
                  Expanded(
                    child: Text(
                      'Porsiyon',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (retiredBarcode)
                    const SizedBox(width: 48)
                  else
                    LiquidGlassSurface(
                      borderRadius: 24,
                      pressScale: 0.92,
                      child: IconButton(
                        tooltip: favorite
                            ? 'Favorilerden çıkar'
                            : 'Favorilere ekle',
                        onPressed: () => _toggleFavorite(item),
                        icon: Icon(
                          favorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: favorite ? colors.streak : scheme.onSurface,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(screenInset, 8, screenInset, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        FoodImage(
                          food: food,
                          size: 64,
                          radius: 17,
                          bg: colors.streakContainer,
                          fg: colors.streak,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                food.name,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (food.brand.isNotEmpty)
                                Text(
                                  food.brand,
                                  style: theme.textTheme.bodyMedium,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (widget.day case final day?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Kayıt tarihi · ${day.day}.${day.month}.${day.year}',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    GlassChoiceBar(
                      labels: [
                        for (final meal in _mealOrder) _mealLabels[meal]!,
                      ],
                      index: _mealOrder.indexOf(_meal),
                      onChanged: (i) => setState(() => _meal = _mealOrder[i]),
                    ),
                    const SizedBox(height: 10),
                    PortionPicker(
                      food: food,
                      amount: _amount,
                      onChanged: (next) => setState(() => _amount = next),
                    ),
                    const SizedBox(height: 10),
                    SectionCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _MacroRing(
                                proteinKcal: proteinKcal,
                                carbsKcal: carbsKcal,
                                fatKcal: fatKcal,
                                proteinColor: colors.protein,
                                carbsColor: colors.carbs,
                                fatColor: colors.fat,
                                trackColor: colors.trackBackground,
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${estimatedNutrition ? 'Tahmini toplam' : 'Toplam'}'
                                      ' · ${servingText(food.servingLabel, _amount)}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                          ),
                                    ),
                                    Text.rich(
                                      TextSpan(
                                        text: '$kcal',
                                        style: TextStyle(
                                          fontSize: 32,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -1,
                                          height: 1.1,
                                          color: scheme.onSurface,
                                        ),
                                        children: [
                                          TextSpan(
                                            text: ' kcal',
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(fontSize: 16),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Divider(height: 1, color: colors.divider),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: _MacroStat(
                                  color: colors.protein,
                                  label: 'Protein',
                                  grams: _fmt1(protein),
                                  percent: pct(proteinKcal),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: _MacroStat(
                                  color: colors.carbs,
                                  label: 'Karbonhidrat',
                                  grams: _fmt1(carbs),
                                  percent: pct(carbsKcal),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: _MacroStat(
                                  color: colors.fat,
                                  label: 'Yağ',
                                  grams: _fmt1(fat),
                                  percent: pct(fatKcal),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroStat extends StatelessWidget {
  const _MacroStat({
    required this.color,
    required this.label,
    required this.grams,
    required this.percent,
  });

  final Color color;
  final String label;
  final String grams;
  final String percent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label == 'Karbonhidrat' &&
                        MediaQuery.textScalerOf(context).scale(12) > 14
                    ? 'Karb.'
                    : label,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            text: grams,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
            ),
            children: [
              TextSpan(
                text: ' g',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
        Text(
          percent,
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _MacroRing extends StatelessWidget {
  const _MacroRing({
    required this.proteinKcal,
    required this.carbsKcal,
    required this.fatKcal,
    required this.proteinColor,
    required this.carbsColor,
    required this.fatColor,
    required this.trackColor,
  });

  final double proteinKcal;
  final double carbsKcal;
  final double fatKcal;
  final Color proteinColor;
  final Color carbsColor;
  final Color fatColor;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: CustomPaint(
        painter: _MacroRingPainter(
          segments: [proteinKcal, carbsKcal, fatKcal],
          colors: [proteinColor, carbsColor, fatColor],
          trackColor: trackColor,
        ),
      ),
    );
  }
}

class _MacroRingPainter extends CustomPainter {
  _MacroRingPainter({
    required this.segments,
    required this.colors,
    required this.trackColor,
  });

  final List<double> segments;
  final List<Color> colors;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 8.0;
    final rect = Offset.zero & size;
    final circleRect = rect.deflate(strokeWidth / 2);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(circleRect, 0, 2 * math.pi, false, trackPaint);

    final total = segments.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return;

    const gap = 0.06; // radians gap between segments
    var start = -math.pi / 2;
    for (var i = 0; i < segments.length; i++) {
      final sweepFull = 2 * math.pi * (segments[i] / total);
      if (sweepFull <= 0) {
        continue;
      }
      final sweep = math.max(0.0, sweepFull - gap);
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(circleRect, start, sweep, false, paint);
      start += sweepFull;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroRingPainter oldDelegate) {
    return oldDelegate.segments.join() != segments.join() ||
        oldDelegate.trackColor != trackColor;
  }
}
