import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../data/custom_food.dart' show parseNutritionNumber;
import '../../theme/app_colors.dart';
import '../../widgets/glass_notice.dart';
import '../../widgets/liquid_glass_surface.dart';
import '../../widgets/water_animations.dart';

String _litres(int ml) => (ml / 1000)
    .toStringAsFixed(3)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');

class WaterTrackerCard extends StatefulWidget {
  const WaterTrackerCard({super.key, this.padding = const EdgeInsets.all(20)});

  final EdgeInsetsGeometry padding;

  @override
  State<WaterTrackerCard> createState() => _WaterTrackerCardState();
}

class _WaterTrackerCardState extends State<WaterTrackerCard> {
  bool _savingIntake = false;
  bool _editingGoal = false;

  Future<void> _adjustIntake(int change) async {
    if (_savingIntake) return;
    final state = context.read<AppState>();
    setState(() => _savingIntake = true);
    HapticFeedback.lightImpact();
    try {
      await state.adjustWaterGlasses(change);
    } catch (_) {
      if (mounted) _showError('Su kaydı kaydedilemedi. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _savingIntake = false);
    }
  }

  Future<void> _editGoal() async {
    if (_editingGoal) return;
    final state = context.read<AppState>();
    setState(() => _editingGoal = true);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    try {
      final goal = await showDialog<int>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: isDark ? 0.48 : 0.28),
        builder: (_) => _WaterGoalDialog(initialMl: state.waterGoalMl),
      );
      if (goal != null && mounted) {
        await state.setWaterGoalMl(goal);
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..removeCurrentSnackBar()
            ..showSnackBar(
              glassNotice(
                content: Text(
                  'Su hedefin ${_litres(goal)} L olarak güncellendi',
                ),
              ),
            );
        }
      }
    } catch (_) {
      if (mounted) _showError('Su hedefi kaydedilemedi. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _editingGoal = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(glassNotice(error: true, content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    final state = context.watch<AppState>();
    final glasses = state.waterGlasses;
    final progress = state.waterGoalProgress;
    final reduceMotion =
        state.reduceMotion || MediaQuery.disableAnimationsOf(context);
    final glassDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);
    final controlStyle = IconButton.styleFrom(
      foregroundColor: theme.colorScheme.onSurfaceVariant,
      disabledForegroundColor: theme.colorScheme.onSurface.withValues(
        alpha: 0.38,
      ),
    );

    return LiquidGlassSurface(
      duration: glassDuration,
      borderRadius: 24,
      child: Padding(
        padding: widget.padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.waterContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.water_drop_rounded, color: colors.water),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Su', style: theme.textTheme.titleMedium),
                      Text(
                        '${_litres(state.waterIntakeMl)} / ${_litres(state.waterGoalMl)} L',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                LiquidGlassSurface(
                  duration: glassDuration,
                  pressScale: reduceMotion ? 1 : 0.96,
                  child: SizedBox.square(
                    dimension: 44,
                    child: IconButton(
                      style: controlStyle,
                      tooltip: 'Su hedefini düzenle',
                      onPressed: _editingGoal ? null : _editGoal,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            WaterWaveBar(
              progress: progress,
              label: '%${(progress * 100).round()}',
              animate: !reduceMotion,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                LiquidGlassSurface(
                  duration: glassDuration,
                  pressScale: reduceMotion ? 1 : 0.96,
                  child: SizedBox.square(
                    dimension: 44,
                    child: IconButton(
                      style: controlStyle,
                      tooltip: 'Bir bardak çıkar',
                      onPressed: _savingIntake || glasses == 0
                          ? null
                          : () => _adjustIntake(-1),
                      icon: const Icon(Icons.remove_rounded),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.local_drink_outlined,
                            size: 18,
                            color: colors.water,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '$glasses bardak',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${AppState.waterGlassMl} ml / bardak',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                LiquidGlassSurface(
                  duration: glassDuration,
                  pressScale: reduceMotion ? 1 : 0.96,
                  child: SizedBox.square(
                    dimension: 44,
                    child: IconButton(
                      style: controlStyle,
                      tooltip: 'Bir bardak ekle',
                      onPressed:
                          _savingIntake || glasses >= AppState.maxWaterGlasses
                          ? null
                          : () => _adjustIntake(1),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WaterGoalDialog extends StatefulWidget {
  const _WaterGoalDialog({required this.initialMl});

  final int initialMl;

  @override
  State<_WaterGoalDialog> createState() => _WaterGoalDialogState();
}

class _WaterGoalDialogState extends State<_WaterGoalDialog> {
  late final _controller = TextEditingController(
    text: _litres(widget.initialMl),
  );
  String? _error;

  int? _readGoal() {
    final litres = parseNutritionNumber(_controller.text);
    if (litres == null || !litres.isFinite) return null;
    final ml = litres * 1000;
    if (ml < AppState.waterGlassMl || ml > AppState.maxWaterGoalMl) return null;
    return ml.round();
  }

  void _step(int ml) {
    final value = ((_readGoal() ?? widget.initialMl) + ml).clamp(
      AppState.waterGlassMl,
      AppState.maxWaterGoalMl,
    );
    final text = _litres(value);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (_error != null) setState(() => _error = null);
  }

  void _save() {
    final goal = _readGoal();
    if (goal == null) {
      setState(() => _error = '0,25–12,5 L arasında bir değer gir.');
      return;
    }
    Navigator.of(context).pop(goal);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(30);
    final rim = highContrast
        ? colors.outline
        : Colors.white.withValues(alpha: isDark ? 0.24 : 0.76);
    final outline = highContrast
        ? colors.outline
        : colors.outline.withValues(alpha: 0.24);
    final inset = colors.surface.withValues(alpha: highContrast ? 1 : 0.48);
    final stepStyle = IconButton.styleFrom(
      backgroundColor: inset,
      foregroundColor: colors.onSurface,
      minimumSize: const Size.square(48),
      side: BorderSide(color: outline),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: BorderSide(color: _error == null ? outline : colors.error),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 352),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.14),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            enabled: !highContrast,
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: highContrast ? colors.surface : null,
                gradient: highContrast
                    ? null
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          colors.surface.withValues(
                            alpha: isDark ? 0.86 : 0.87,
                          ),
                          colors.surface.withValues(
                            alpha: isDark ? 0.71 : 0.64,
                          ),
                        ],
                      ),
                borderRadius: radius,
                border: Border.all(color: rim),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'Günlük su hedefi',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'İptal',
                          onPressed: () => Navigator.of(context).pop(),
                          style: stepStyle,
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        IconButton(
                          style: stepStyle,
                          tooltip: 'Hedefi 250 ml azalt',
                          onPressed: () => _step(-AppState.waterGlassMl),
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            label: 'Hedef (litre)',
                            child: TextField(
                              controller: _controller,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.done,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                              onChanged: (_) {
                                if (_error != null) {
                                  setState(() => _error = null);
                                }
                              },
                              onSubmitted: (_) => _save(),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: inset,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 12,
                                ),
                                suffixText: 'L',
                                suffixStyle: theme.textTheme.labelLarge
                                    ?.copyWith(color: colors.onSurfaceVariant),
                                enabledBorder: fieldBorder,
                                focusedBorder: fieldBorder.copyWith(
                                  borderSide: BorderSide(
                                    color: _error == null
                                        ? colors.primary
                                        : colors.error,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          style: stepStyle,
                          tooltip: 'Hedefi 250 ml artır',
                          onPressed: () => _step(AppState.waterGlassMl),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.error,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _save,
                      child: const Text('Kaydet'),
                    ),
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
