import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'liquid_glass_dialog.dart';
import 'liquid_glass_surface.dart';

Future<DateTime?> showLiquidGlassDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) => showDialog<DateTime>(
  context: context,
  builder: (_) => _GlassDatePicker(
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
  ),
);

class _GlassDatePicker extends StatefulWidget {
  const _GlassDatePicker({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<_GlassDatePicker> createState() => _GlassDatePickerState();
}

class _GlassDatePickerState extends State<_GlassDatePicker> {
  late DateTime _selected = DateUtils.dateOnly(widget.initialDate);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LiquidGlassDialog(
      maxWidth: 420,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Tarih seç', style: theme.textTheme.titleLarge),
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
          ),
          Theme(
            data: theme.copyWith(
              datePickerTheme: theme.datePickerTheme.copyWith(
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                dividerColor: Colors.transparent,
                dayShape: const WidgetStatePropertyAll(CircleBorder()),
                dayOverlayColor: WidgetStatePropertyAll(
                  theme.colorScheme.primary.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Localizations.override(
              context: context,
              locale: const Locale('tr'),
              delegates: GlobalMaterialLocalizations.delegates,
              child: CalendarDatePicker(
                initialDate: _selected,
                firstDate: widget.firstDate,
                lastDate: widget.lastDate,
                onDateChanged: (date) => setState(() => _selected = date),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(_selected),
            child: const Text('Seç'),
          ),
        ],
      ),
    );
  }
}
