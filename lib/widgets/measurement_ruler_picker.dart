import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A horizontal scale with native scrolling and a fixed center pointer.
/// Only visible ticks are painted. Values use the caller's unit and step.
class MeasurementRulerPicker extends StatefulWidget {
  const MeasurementRulerPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.onInteractionStart,
    this.isEditing = false,
    required this.minimum,
    required this.maximum,
    required this.step,
    required this.label,
    required this.unit,
    this.formatLabel,
  });

  final double minimum;
  final double maximum;
  final double step;
  final String label;
  final String unit;
  final String Function(double)? formatLabel;

  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback? onInteractionStart;
  final bool isEditing;

  @override
  State<MeasurementRulerPicker> createState() => _MeasurementRulerPickerState();
}

class _MeasurementRulerPickerState extends State<MeasurementRulerPicker> {
  static const _tickExtent = 10.0;
  int get _tickCount =>
      ((widget.maximum - widget.minimum) / widget.step).round();
  String _format(double value) =>
      widget.formatLabel?.call(value) ??
      (value == value.roundToDouble()
          ? value.round().toString()
          : value.toStringAsFixed(1).replaceAll('.', ','));
  late final ScrollController _scrollController = ScrollController(
    initialScrollOffset: _offsetFor(widget.value),
  )..addListener(_onScroll);
  late double _reportedValue = widget.value;
  bool _syncing = false;
  bool _interacting = false;
  int _revision = 0;

  // Decimal steps must not leak floating-point noise into persisted weights.
  double _valueForTick(num tick) =>
      double.parse((widget.minimum + tick * widget.step).toStringAsFixed(6));

  double _offsetFor(double value) =>
      (value.clamp(widget.minimum, widget.maximum).toDouble() -
          widget.minimum) *
      (1 / widget.step) *
      _tickExtent;

  @override
  void didUpdateWidget(MeasurementRulerPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A value reported by this scroll must not reposition the same scroll.
    // Manual input, however, moves the ruler to the exact entered value.
    final startingManualEntry = widget.isEditing && !oldWidget.isEditing;
    final changedRange =
        oldWidget.minimum != widget.minimum ||
        oldWidget.maximum != widget.maximum ||
        oldWidget.step != widget.step;
    if (!startingManualEntry &&
        !changedRange &&
        (widget.value == oldWidget.value ||
            (widget.value - _reportedValue).abs() < 0.000001)) {
      return;
    }
    _reportedValue = widget.value;
    _revision++;
    if (!_scrollController.hasClients) return;
    _syncing = true;
    _scrollController.jumpTo(_offsetFor(widget.value));
    _syncing = false;
  }

  void _onScroll() {
    if (_syncing ||
        widget.isEditing ||
        !_interacting ||
        !_scrollController.hasClients) {
      return;
    }
    final tick = (_scrollController.offset / _tickExtent).round().clamp(
      0,
      _tickCount,
    );
    final value = _valueForTick(tick);
    if ((value - _reportedValue).abs() < 0.000001) return;
    _reportedValue = value;
    widget.onChanged(value);
  }

  void _snap() {
    final revision = _revision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          revision != _revision ||
          widget.isEditing ||
          !_scrollController.hasClients ||
          _scrollController.position.isScrollingNotifier.value) {
        return;
      }
      final target =
          (_scrollController.offset / _tickExtent)
              .round()
              .clamp(0, _tickCount)
              .toDouble() *
          _tickExtent;
      final value = _valueForTick(target / _tickExtent);
      if ((value - _reportedValue).abs() >= 0.000001) {
        _reportedValue = value;
        widget.onChanged(value);
      }
      if ((target - _scrollController.offset).abs() < 0.1) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scrollController.jumpTo(target);
      } else {
        unawaited(
          _scrollController.animateTo(
            target,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    });
  }

  void _step(int direction) {
    widget.onInteractionStart?.call();
    widget.onChanged(_steppedValue(direction));
  }

  double _steppedValue(int direction) {
    final tick = ((widget.value - widget.minimum) / widget.step).round();
    return _valueForTick((tick + direction).clamp(0, _tickCount));
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final highContrast = MediaQuery.highContrastOf(context);
    final labelStyle = theme.textTheme.bodySmall!.copyWith(
      color: scheme.onSurfaceVariant,
      fontSize: 13,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final scaler = MediaQuery.textScalerOf(context);
    final height = 92.0 + scaler.scale(13);

    return Semantics(
      label: widget.label,
      value: '${_format(widget.value)} ${widget.unit}',
      increasedValue: '${_format(_steppedValue(1))} ${widget.unit}',
      decreasedValue: '${_format(_steppedValue(-1))} ${widget.unit}',
      onIncrease: widget.value < widget.maximum ? () => _step(1) : null,
      onDecrease: widget.value > widget.minimum ? () => _step(-1) : null,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(
              alpha: highContrast ? 0.08 : 0.03,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: scheme.onSurface.withValues(
                alpha: highContrast ? 0.35 : 0.10,
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              height: height,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification.depth != 0) return false;
                          if (notification is ScrollStartNotification &&
                              notification.dragDetails != null) {
                            _revision++;
                            _interacting = true;
                            widget.onInteractionStart?.call();
                          }
                          if (notification is ScrollEndNotification) {
                            final wasInteracting = _interacting;
                            _interacting = false;
                            if (wasInteracting && !_syncing) _snap();
                          }
                          return false;
                        },
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          scrollDirection: Axis.horizontal,
                          reverse:
                              Directionality.of(context) == TextDirection.rtl,
                          physics: const ClampingScrollPhysics(),
                          child: SizedBox(
                            width:
                                constraints.maxWidth + _tickCount * _tickExtent,
                            height: height,
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (rect) => const LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black,
                              Colors.black,
                              Colors.transparent,
                            ],
                            stops: [0, 0.12, 0.88, 1],
                          ).createShader(rect),
                          child: CustomPaint(
                            painter: _WeightScalePainter(
                              controller: _scrollController,
                              initialOffset: _offsetFor(widget.value),
                              tickExtent: _tickExtent,
                              tickCount: _tickCount,
                              minimum: widget.minimum,
                              step: widget.step,
                              formatLabel: _format,
                              majorColor: scheme.onSurface.withValues(
                                alpha: highContrast ? 0.85 : 0.50,
                              ),
                              minorColor: scheme.onSurface.withValues(
                                alpha: highContrast ? 0.55 : 0.20,
                              ),
                              labelStyle: labelStyle,
                              textScaler: scaler,
                              textDirection: Directionality.of(context),
                            ),
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _WeightPointerPainter(scheme.primary),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeightScalePainter extends CustomPainter {
  _WeightScalePainter({
    required this.controller,
    required this.initialOffset,
    required this.tickExtent,
    required this.tickCount,
    required this.minimum,
    required this.step,
    required this.formatLabel,
    required this.majorColor,
    required this.minorColor,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
  }) : super(repaint: controller);

  final ScrollController controller;
  final double initialOffset;
  final double tickExtent;
  final int tickCount;
  final double minimum;
  final double step;
  final String Function(double) formatLabel;
  final Color majorColor;
  final Color minorColor;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final offset = controller.hasClients ? controller.offset : initialOffset;
    final center = size.width / 2;
    final first = math.max(0, ((offset - center) / tickExtent).floor() - 1);
    final last = math.min(
      tickCount,
      ((offset + center) / tickExtent).ceil() + 1,
    );
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var tick = first; tick <= last; tick++) {
      final x = center + tick * tickExtent - offset;
      final major = tick % 10 == 0;
      final half = tick % 5 == 0;
      paint
        ..color = major ? majorColor : minorColor
        ..strokeWidth = major ? 1.8 : 1.2;
      canvas.drawLine(
        Offset(x, 29),
        Offset(x, major ? 65 : (half ? 55 : 43)),
        paint,
      );
      if (!major) continue;
      final label = TextPainter(
        text: TextSpan(
          text: formatLabel(minimum + tick * step),
          style: labelStyle,
        ),
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout();
      label.paint(canvas, Offset(x - label.width / 2, 76));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_WeightScalePainter oldDelegate) =>
      controller != oldDelegate.controller ||
      minimum != oldDelegate.minimum ||
      step != oldDelegate.step ||
      formatLabel != oldDelegate.formatLabel ||
      initialOffset != oldDelegate.initialOffset ||
      majorColor != oldDelegate.majorColor ||
      minorColor != oldDelegate.minorColor ||
      labelStyle != oldDelegate.labelStyle ||
      textScaler != oldDelegate.textScaler ||
      textDirection != oldDelegate.textDirection;
}

class _WeightPointerPainter extends CustomPainter {
  const _WeightPointerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    canvas.drawPath(
      Path()
        ..moveTo(x - 6, 10)
        ..lineTo(x + 6, 10)
        ..lineTo(x, 18)
        ..close(),
      Paint()..color = color,
    );
    canvas.drawLine(
      Offset(x, 27),
      Offset(x, 68),
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WeightPointerPainter oldDelegate) =>
      color != oldDelegate.color;
}
