import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'liquid_glass_dialog.dart';
import 'liquid_glass_surface.dart';

Future<TimeOfDay?> showLiquidGlassTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) => showDialog<TimeOfDay>(
  context: context,
  builder: (_) => _GlassTimePicker(initialTime: initialTime),
);

class _GlassTimePicker extends StatefulWidget {
  const _GlassTimePicker({required this.initialTime});

  final TimeOfDay initialTime;

  @override
  State<_GlassTimePicker> createState() => _GlassTimePickerState();
}

class _GlassTimePickerState extends State<_GlassTimePicker> {
  late int _hour = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _minute);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Widget _wheel(
    BuildContext context, {
    required String label,
    required int count,
    required FixedExtentScrollController controller,
    required ValueChanged<int> onSelected,
  }) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          SizedBox(
            height: 200,
            child: CupertinoPicker.builder(
              scrollController: controller,
              itemExtent: MediaQuery.textScalerOf(
                context,
              ).scale(34).clamp(48.0, 90.0),
              useMagnifier: true,
              magnification: 1.08,
              diameterRatio: 1.5,
              selectionOverlay: null,
              childCount: count,
              onSelectedItemChanged: onSelected,
              itemBuilder: (context, index) => Center(
                child: Text(
                  index.toString().padLeft(2, '0'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final itemHeight = MediaQuery.textScalerOf(
      context,
    ).scale(34).clamp(48.0, 90.0);
    return LiquidGlassDialog(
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
                    'Hatırlatma saati',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ),
              LiquidGlassSurface(
                child: SizedBox.square(
                  dimension: 44,
                  child: IconButton(
                    tooltip: 'Vazgeç',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: (200 - itemHeight) / 2,
                height: itemHeight,
                child: IgnorePointer(
                  child: LiquidGlassSurface(
                    droplet: true,
                    borderRadius: 18,
                    tint: theme.colorScheme.primary,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Row(
                children: [
                  _wheel(
                    context,
                    label: 'Saat',
                    count: 24,
                    controller: _hours,
                    onSelected: (value) => _hour = value,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: Text(':', style: theme.textTheme.headlineMedium),
                  ),
                  _wheel(
                    context,
                    label: 'Dakika',
                    count: 60,
                    controller: _minutes,
                    onSelected: (value) => _minute = value,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.of(
              context,
            ).pop(TimeOfDay(hour: _hour, minute: _minute)),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }
}
