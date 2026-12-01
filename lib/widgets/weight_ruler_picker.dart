import 'package:flutter/material.dart';

import 'measurement_ruler_picker.dart';

/// The weight scale shared by measurement dialogs. One tick is 100 g.
class WeightRulerPicker extends StatelessWidget {
  const WeightRulerPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.onInteractionStart,
    this.isEditing = false,
  });

  static const minKg = 30.0;
  static const maxKg = 300.0;
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback? onInteractionStart;
  final bool isEditing;

  @override
  Widget build(BuildContext context) => MeasurementRulerPicker(
    value: value,
    onChanged: onChanged,
    onInteractionStart: onInteractionStart,
    isEditing: isEditing,
    minimum: minKg,
    maximum: maxKg,
    step: 0.1,
    label: 'Kilo seçimi',
    unit: 'kilogram',
  );
}
