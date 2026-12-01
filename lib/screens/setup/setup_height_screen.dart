import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../router.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/liquid_glass_surface.dart';
import '../../widgets/liquid_glass_segment.dart';
import '../../widgets/measurement_ruler_picker.dart';

/// Port of project/SetupHeight.dc.html — step 3/6 of the setup flow.
///
/// The shared numbered ruler snaps to the selected measurement.
/// The cm/ft-in toggle only changes how the value is *displayed* — the
/// underlying value and the drag ruler stay in centimeters (simplification).
class SetupHeightScreen extends StatefulWidget {
  const SetupHeightScreen({super.key});

  @override
  State<SetupHeightScreen> createState() => _SetupHeightScreenState();
}

class _SetupHeightScreenState extends State<SetupHeightScreen> {
  late double _heightCm = AppState.instance.draft.heightCm;
  bool _isCm = true;

  String get _valueText {
    if (_isCm) return _heightCm.round().toString();
    final totalInches = (_heightCm / 2.54).round();
    final feet = totalInches ~/ 12;
    final inches = totalInches % 12;
    return "$feet'$inches\"";
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SetupProgressHeader(step: 3, label: 'Boy'),
                  const SizedBox(height: 32),
                  Text(
                    'Boyun kaç?',
                    style: textTheme.headlineLarge?.copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cetveli sağa sola kaydırarak boyunu ayarla.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 32),
                  _UnitToggle(
                    leftLabel: 'cm',
                    rightLabel: 'ft / in',
                    isLeft: _isCm,
                    onChanged: (isLeft) => setState(() => _isCm = isLeft),
                  ),
                  const SizedBox(height: 48),
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _valueText,
                            style: const TextStyle(
                              fontSize: 64,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.5,
                            ),
                          ),
                          if (_isCm) ...[
                            const SizedBox(width: 8),
                            Text(
                              'cm',
                              style: textTheme.bodyMedium?.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  MeasurementRulerPicker(
                    value: _heightCm,
                    minimum: 120,
                    maximum: 220,
                    step: 1,
                    label: 'Boy seçimi',
                    unit: _isCm ? 'santimetre' : '',
                    formatLabel: _isCm
                        ? null
                        : (value) {
                            final inches = (value / 2.54).round();
                            return "${inches ~/ 12}'${inches % 12}\"";
                          },
                    onChanged: (value) => setState(() => _heightCm = value),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 24,
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    AppState.instance.draft.heightCm = _heightCm;
                    Navigator.of(context).pushNamed(AppRoutes.setupWeight);
                  },
                  child: const Text('Devam'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segmented cm / ft-in (or kg / lb) unit toggle used on the height and
/// weight setup screens.
class _UnitToggle extends StatelessWidget {
  const _UnitToggle({
    required this.leftLabel,
    required this.rightLabel,
    required this.isLeft,
    required this.onChanged,
  });

  final String leftLabel;
  final String rightLabel;
  final bool isLeft;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: 24,
      child: Container(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            Expanded(
              child: _segment(
                context,
                leftLabel,
                isLeft,
                () => onChanged(true),
              ),
            ),
            Expanded(
              child: _segment(
                context,
                rightLabel,
                !isLeft,
                () => onChanged(false),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassSegment(
      selected: selected,
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: selected
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// The "Adım X / 6" step header + back button + progress dots used by every
/// screen in the setup flow (project/Setup*.dc.html). Duplicated privately in
/// each setup screen file rather than extracted to a shared widget, since
/// each of these screens is edited independently.
class _SetupProgressHeader extends StatelessWidget {
  const _SetupProgressHeader({required this.step, required this.label});

  static const totalSteps = 6;

  final int step;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = context.dengeColors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const AppBackButton(),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    'Adım $step / $totalSteps',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: List.generate(totalSteps, (i) {
                  final filled = i < step;
                  return Expanded(
                    child: Container(
                      margin: EdgeInsets.only(
                        right: i == totalSteps - 1 ? 0 : 4,
                      ),
                      height: 6,
                      decoration: BoxDecoration(
                        color: filled ? scheme.primary : colors.trackBackground,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
