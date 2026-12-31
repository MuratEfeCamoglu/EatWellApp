import '../../widgets/day_summary_builder.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/food_measure.dart';
import '../../data/stats/daily_summary.dart';
import '../../widgets/liquid_glass_dialog.dart';
import '../../widgets/liquid_glass_surface.dart';

class MealTray extends StatelessWidget {
  const MealTray({
    super.key,
    required this.meal,
    required this.title,
    this.day,
  });
  final DateTime? day;
  final MealType meal;
  final String title;
  @override
  Widget build(BuildContext context) => DaySummaryBuilder(
    day: day,
    builder: (context, summary) => _content(context, summary.meal(meal)),
  );
  Widget _content(BuildContext context, MealSummary summary) {
    final groups = groupServings(summary.entries);
    if (groups.isEmpty) return const SizedBox.shrink();
    void open() {
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      showLiquidGlassBottomSheet<void>(
        context: context,
        builder: (_) => _MealEditor(day: day, meal: meal, title: title),
      );
    }

    final compact = MediaQuery.viewInsetsOf(context).bottom > 0;
    final theme = Theme.of(context);
    final preview = groups
        .map((g) {
          final metric = metricQuantity(g.first.servingLabel, g.amount);
          return '${g.first.foodName}${metric != null
              ? ' · $metric'
              : g.amount == 1
              ? ''
              : ' ×${g.count}'}';
        })
        .join('  ·  ');
    double drag = 0;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: GestureDetector(
          onVerticalDragStart: (_) => drag = 0,
          onVerticalDragUpdate: (d) => drag += d.delta.dy,
          onVerticalDragEnd: (d) {
            if (drag < -16 || (d.primaryVelocity ?? 0) < -120) open();
          },
          child: LiquidGlassSurface(
            borderRadius: 24,
            tint: theme.colorScheme.primary,
            child: InkWell(
              key: const ValueKey('meal-tray'),
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.restaurant_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!compact)
                            Text(
                              '${groups.length} çeşit · ${summary.kcal} kcal',
                              style: theme.textTheme.titleSmall,
                            ),
                          Text(
                            compact
                                ? '${summary.kcal} kcal · $preview'
                                : preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_up_rounded),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MealEditor extends StatefulWidget {
  const _MealEditor({required this.meal, required this.title, this.day});
  final DateTime? day;
  final MealType meal;
  final String title;
  @override
  State<_MealEditor> createState() => _MealEditorState();
}

class _MealEditorState extends State<_MealEditor> {
  bool busy = false;
  String? error;
  FoodLogEntry? removed;
  Future<void> change(FoodLogEntry entry, int step) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final state = context.read<AppState>();
    final metric = metricOf(entry.servingLabel);
    final increment =
        metric != null &&
            metricQuantity(entry.servingLabel, entry.amount) != null
        ? 1 / metric.size
        : 1.0;
    final next = double.parse(
      (entry.amount + increment * step).toStringAsPrecision(12),
    );
    try {
      if (step == 0) {
        await state.restoreEntry(entry.id);
        removed = null;
      } else if (next <= 0.0000001) {
        await state.deleteEntry(entry.id);
        removed = entry;
      } else {
        await state.updateEntry(entry.id, amount: next, original: entry);
      }
    } catch (_) {
      error = 'Miktar değiştirilemedi. Tekrar dene.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DaySummaryBuilder(
    day: widget.day,
    builder: (context, summary) => _content(context, summary.meal(widget.meal)),
  );
  Widget _content(BuildContext context, MealSummary meal) {
    final totals = DailySummary.fromEntries(meal.entries);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.title} · ${meal.kcal} kcal',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Protein ${totals.proteinG.round()} g   ·   Karb. ${totals.carbsG.round()} g   ·   Yağ ${totals.fatG.round()} g',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          for (final g in groupServings(meal.entries))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.first.foodName,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          [
                            if (g.first.brand.isNotEmpty) g.first.brand,
                            g.first.servingLabel,
                            '${g.kcal} kcal',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  LiquidGlassSurface(
                    showShadow: false,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final step in [-1, 1]) ...[
                          if (step == 1)
                            Text(
                              metricQuantity(g.first.servingLabel, g.amount) ??
                                  '×${g.count}',
                              style: theme.textTheme.labelLarge,
                            ),
                          IconButton(
                            tooltip:
                                '${g.first.foodName} ${step == 1 ? 'artır' : 'azalt'}',
                            onPressed: busy
                                ? null
                                : () => change(g.items.last, step),
                            icon: Icon(
                              step == 1
                                  ? Icons.add_rounded
                                  : Icons.remove_rounded,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (meal.entries.isEmpty) const Text('Bu öğünde yiyecek yok.'),
          if (removed != null)
            TextButton(
              onPressed: busy ? null : () => change(removed!, 0),
              child: Text('${removed!.foodName} kaldırıldı · Geri al'),
            ),
          if (error != null)
            Text(error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
      ),
    );
  }
}
