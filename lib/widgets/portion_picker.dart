import 'package:flutter/material.dart';
import '../data/food_measure.dart';
import '../data/models.dart';
import 'liquid_glass_dialog.dart';
import 'glass_choice_bar.dart';
import 'liquid_glass_surface.dart';

class PortionPicker extends StatefulWidget {
  const PortionPicker({
    super.key,
    required this.food,
    required this.amount,
    required this.onChanged,
  });
  final FoodItem food;
  final double amount;
  final ValueChanged<double> onChanged;
  @override
  State<PortionPicker> createState() => _PortionPickerState();
}

class _PortionPickerState extends State<PortionPicker> {
  late final measures = measuresFor(widget.food);
  late FoodMeasure unit = measures.first;
  double get value => widget.amount / unit.perUnit;
  double get limit => unit.metric ? 10000 : 1000;
  double origin = 0;
  double distance = 0;
  void setValue(double next) {
    final normalized = next.clamp(0.01, limit) * unit.perUnit;
    widget.onChanged(double.parse(normalized.toStringAsPrecision(12)));
  }

  void adjust(int direction) {
    final next = value + unit.step * direction;
    setValue(next <= 0 ? value.clamp(0.01, unit.step) : next);
  }

  Future<void> enter() async {
    final result = await showLiquidGlassBottomSheet<double>(
      context: context,
      builder: (_) =>
          _AmountForm(unit: unit.label, initial: quantity(value), max: limit),
    );
    if (mounted && result != null) setValue(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final metric = metricOf(widget.food.servingLabel);
    final conversion = metric == null
        ? widget.food.servingLabel
        : '${quantity(metric.size * widget.amount)} ${metric.unit}';
    return LiquidGlassSurface(
      borderRadius: 26,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        child: Column(
          children: [
            if (measures.length > 1)
              GlassChoiceBar(
                labels: [
                  for (final m in measures)
                    m.label == 'g'
                        ? 'Gram'
                        : m.label == 'ml'
                        ? 'Mililitre'
                        : m.label[0].toUpperCase() + m.label.substring(1),
                ],
                index: measures.indexOf(unit),
                onChanged: (i) => setState(() => unit = measures[i]),
              ),
            const SizedBox(height: 5),
            Row(
              children: [
                LiquidGlassSurface(
                  droplet: true,
                  pressScale: 0.94,
                  child: IconButton(
                    tooltip: 'Miktarı azalt',
                    color: scheme.onSurface,
                    icon: const Icon(Icons.remove_rounded),
                    onPressed: () => adjust(-1),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    key: const ValueKey('enter-amount'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: enter,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              '${quantity(value)} ${unit.label}',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontSize: unit.label.length > 5 ? 22 : 29,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                LiquidGlassSurface(
                  droplet: true,
                  pressScale: 0.94,
                  child: IconButton(
                    tooltip: 'Miktarı artır',
                    color: scheme.onSurface,
                    icon: const Icon(Icons.add_rounded),
                    onPressed: () => adjust(1),
                  ),
                ),
              ],
            ),
            if (unit.estimate || !unit.metric)
              Text(
                unit.estimate
                    ? 'Yaklaşık $conversion · Ölçü tahminidir'
                    : conversion,
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            Semantics(
              label: 'Miktar cetveli',
              value: '${quantity(value)} ${unit.label}',
              increasedValue:
                  '${quantity((value + unit.step).clamp(0.01, limit))} ${unit.label}',
              decreasedValue:
                  '${quantity(value > unit.step ? value - unit.step : value)} ${unit.label}',
              onIncrease: () => adjust(1),
              onDecrease: () => adjust(-1),
              child: GestureDetector(
                key: const ValueKey('portion-ruler'),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) {
                  origin = value;
                  distance = 0;
                },
                onHorizontalDragUpdate: (d) {
                  distance += d.delta.dx;
                  final ticks = (distance / 12).round();
                  final next = origin - ticks * unit.step;
                  setValue(
                    next < unit.step && ticks > 0
                        ? origin.clamp(0.01, unit.step)
                        : next,
                  );
                },
                child: CustomPaint(
                  size: const Size(double.infinity, 58),
                  painter: _Ruler(
                    value,
                    unit.step,
                    scheme.primary,
                    scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 2,
              runSpacing: 4,
              children: [
                for (final n in unit.presets)
                  Builder(
                    builder: (context) {
                      final selected = (value - n).abs() < 0.00001;
                      final button = TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(42, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: selected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        onPressed: () => setValue(n),
                        child: Text(
                          '${quantity(n)}${unit.metric ? ' ${unit.label}' : ''}',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w900
                                : FontWeight.w700,
                          ),
                        ),
                      );
                      return Semantics(
                        selected: selected,
                        child: selected
                            ? LiquidGlassSurface(
                                droplet: true,
                                tint: scheme.primary,
                                showShadow: false,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                  ),
                                  child: button,
                                ),
                              )
                            : Padding(
                                padding: const EdgeInsets.all(1),
                                child: button,
                              ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.food.caloriesPer100g} kcal / ${widget.food.servingLabel}',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountForm extends StatefulWidget {
  const _AmountForm({
    required this.unit,
    required this.initial,
    required this.max,
  });
  final String unit, initial;
  final double max;
  @override
  State<_AmountForm> createState() => _AmountFormState();
}

class _AmountFormState extends State<_AmountForm> {
  late final controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit() {
    final text = controller.text.trim().replaceAll(',', '.');
    final value = double.tryParse(text);
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(text) ||
        value == null ||
        value <= 0 ||
        value > widget.max) {
      setState(
        () =>
            error = '0,01 ile ${quantity(widget.max)} arasında bir değer gir.',
      );
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          autofocus: true,
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => submit,
          decoration: InputDecoration(
            labelText: 'Miktar (${widget.unit})',
            errorText: error,
            errorMaxLines: 2,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: submit, child: const Text('Uygula')),
      ],
    ),
  );
}

class _Ruler extends CustomPainter {
  _Ruler(this.value, this.step, this.accent, this.color);
  final double value, step;
  final Color accent, color;
  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.width / 2;
    final index = value / step;
    final span = (mid / 12).ceil();
    for (int i = index.floor() - span; i <= index.ceil() + span; i++) {
      final x = mid + (i - index) * 12;
      if (i < 0 || x < 1 || x > size.width - 1) continue;
      final major = i % 5 == 0;
      final brush = Paint()
        ..strokeWidth = major ? 2 : 1.3
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(
          alpha: (major ? 0.8 : 0.36) * (1 - 0.65 * (x - mid).abs() / mid),
        );
      canvas.drawLine(Offset(x, 14), Offset(x, major ? 34 : 25), brush);
      if (major) {
        final text = TextPainter(
          text: TextSpan(
            text: quantity(i * step),
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        if (x > text.width / 2 && x < size.width - text.width / 2) {
          text.paint(canvas, Offset(x - text.width / 2, 39));
        }
        text.dispose();
      }
    }
    canvas.drawPath(
      Path()
        ..moveTo(mid - 3, 2)
        ..quadraticBezierTo(mid - 5, 2, mid - 4, 4)
        ..lineTo(mid - 1, 9)
        ..quadraticBezierTo(mid, 10, mid + 1, 9)
        ..lineTo(mid + 4, 4)
        ..quadraticBezierTo(mid + 5, 2, mid + 3, 2)
        ..close(),
      Paint()..color = accent,
    );
    canvas.drawLine(
      Offset(mid, 13),
      Offset(mid, 35),
      Paint()
        ..color = accent
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Ruler old) =>
      old.value != value ||
      old.step != step ||
      old.accent != accent ||
      old.color != color;
}
