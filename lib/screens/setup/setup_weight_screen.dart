import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/liquid_glass_surface.dart';
import '../../widgets/liquid_glass_segment.dart';
import '../../widgets/measurement_ruler_picker.dart';

/// Port of project/SetupWeight.dc.html — step 4/6 of the setup flow.
///
/// The shared numbered ruler snaps to the selected measurement. The kg/lb toggle only changes how the
/// value is *displayed* — the underlying value stays in kilograms
/// (simplification). The BMI shown uses the height entered on the previous
/// setup step, carried over via [AppState.draft].
class SetupWeightScreen extends StatefulWidget {
  const SetupWeightScreen({super.key});

  @override
  State<SetupWeightScreen> createState() => _SetupWeightScreenState();
}

class _SetupWeightScreenState extends State<SetupWeightScreen> {
  late double _weightKg = AppState.instance.draft.weightKg;
  bool _isKg = true;

  String get _valueText {
    final v = _isKg ? _weightKg : _weightKg * 2.20462;
    return v.toStringAsFixed(1).replaceAll('.', ',');
  }

  double get _bmi {
    final heightM = AppState.instance.draft.heightCm / 100;
    return _weightKg / (heightM * heightM);
  }

  /// The WHO range only holds for adults; younger users get a note instead of
  /// a target that would be wrong for them.
  String get _bmiRangeText => AppState.instance.draft.age >= 18
      ? 'Olması gereken aralık: 18,5 – 24,9'
      : '18 yaşından küçüklerde uygun aralık yaşa ve cinsiyete göre değişir.';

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
                  const _SetupProgressHeader(step: 4, label: 'Kilo'),
                  const SizedBox(height: 32),
                  Text(
                    'Şu anki kilon?',
                    style: textTheme.headlineLarge?.copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Başlangıç noktanı kaydedelim; ilerlemeni buna göre göstereceğiz.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 32),
                  _UnitToggle(
                    leftLabel: 'kg',
                    rightLabel: 'lb',
                    isLeft: _isKg,
                    onChanged: (isLeft) => setState(() => _isKg = isLeft),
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
                          const SizedBox(width: 8),
                          Text(
                            _isKg ? 'kg' : 'lb',
                            style: textTheme.bodyMedium?.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  MeasurementRulerPicker(
                    value: _weightKg,
                    minimum: 30,
                    maximum: 200,
                    step: 0.1,
                    label: 'Kilo seçimi',
                    unit: _isKg ? 'kilogram' : 'libre',
                    formatLabel: _isKg
                        ? null
                        : (value) => (value * 2.20462)
                              .toStringAsFixed(1)
                              .replaceAll('.', ','),
                    onChanged: (value) => setState(() => _weightKg = value),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.monitor_weight_rounded,
                          size: 20,
                          color: AppTheme.primaryText(scheme.brightness),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Vücut kitle indeksin: ${_bmi.toStringAsFixed(1).replaceAll('.', ',')}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryText(
                                    scheme.brightness,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _bmiRangeText,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.primaryText(
                                    scheme.brightness,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                    AppState.instance.draft.weightKg = _weightKg;
                    Navigator.of(context).pushNamed(AppRoutes.setupActivity);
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
