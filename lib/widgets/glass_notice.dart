import '../data/db/date_key.dart';
import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../data/food_measure.dart';
import '../data/stats/daily_summary.dart';
import 'liquid_glass_surface.dart';

SnackBar glassNotice({
  required Widget content,
  bool error = false,
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 4),
}) => SnackBar(
  behavior: SnackBarBehavior.floating,
  elevation: 0,
  duration: duration,
  persist: false,
  backgroundColor: Colors.transparent,
  padding: EdgeInsets.zero,
  margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
  content: Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final color = error ? scheme.error : scheme.primary;
      return LiquidGlassSurface(
        blursBackdrop: true,
        borderRadius: 22,
        child: ColoredBox(
          color: scheme.surface.withValues(alpha: 0.68),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                children: [
                  Icon(
                    error
                        ? Icons.error_outline_rounded
                        : Icons.check_circle_rounded,
                    color: color,
                    size: 21,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DefaultTextStyle(
                      style: theme.textTheme.bodyMedium!.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                      child: content,
                    ),
                  ),
                  if (action != null)
                    TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).removeCurrentSnackBar();
                        action.onPressed();
                      },
                      child: Text(action.label),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  ),
);

void showFoodAdded(
  ScaffoldMessengerState messenger,
  AppState state,
  FoodLogEntry entry,
) {
  if (!messenger.mounted) return;
  final group = groupServings(
    state.todayEntries,
  ).where((g) => g.items.any((e) => e.id == entry.id)).firstOrNull;
  const destinations = {
    MealType.breakfast: 'kahvaltıya',
    MealType.lunch: 'öğle yemeğine',
    MealType.dinner: 'akşam yemeğine',
    MealType.snack: 'ara öğüne',
  };
  final message = group != null && group.items.length > 1
      ? '${entry.foodName} miktarı ${metricQuantity(entry.servingLabel, group.amount) ?? group.count} oldu'
      : '${entry.foodName} ${destinations[entry.meal]} eklendi';
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      glassNotice(
        content: Text(
          entry.date == dateKey(state.clock())
              ? message
              : "${entry.date.split('-').reversed.join('.')} · $message",
        ),
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () async {
            try {
              await state.deleteEntry(entry.id);
            } catch (_) {
              if (messenger.mounted) {
                messenger.showSnackBar(
                  glassNotice(
                    error: true,
                    content: const Text('Ekleme geri alınamadı.'),
                  ),
                );
              }
            }
          },
        ),
      ),
    );
}
