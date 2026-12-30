import 'models.dart';

const usFluidOunceMl = 29.5735;

String quantity(num value) => value
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');

/// Each conversion is relative to the stored serving, not necessarily 100 g.
class FoodMeasure {
  const FoodMeasure(this.label, this.perUnit, {this.estimate = false});
  final String label;
  final double perUnit;
  final bool estimate;
  bool get metric => label == 'g' || label == 'ml';
  double get step => metric ? 1 : 0.5;
  List<double> get presets => label == 'g'
      ? [10, 15, 30, 50, 100]
      : label == 'ml'
      ? [50, 100, 150, 200, 250]
      : [0.5, 1, 1.5, 2];
}

typedef Metric = ({double size, String unit});
final _simple = RegExp(
  r'^\d+(?:[.,]\d+)?\s*(?:g|ml|kg|l|gr|gram|cl)$',
  caseSensitive: false,
);

Metric? metricOf(String label) {
  final match = RegExp(
    r'(?:^|[\s(])(\d+(?:[.,]\d+)?)\s*(ml|g|kg|l|gr|gram|cl)(?=$|[\s)])',
    caseSensitive: false,
  ).firstMatch(label);
  if (match == null) return null;
  final unit = match[2]!.toLowerCase();
  final amount = double.parse(match[1]!.replaceAll(',', '.'));
  if (!amount.isFinite || amount <= 0) return null;
  return (
    size:
        amount *
        (unit == 'l' || unit == 'kg'
            ? 1000
            : unit == 'cl'
            ? 10
            : 1),
    unit: const ['ml', 'cl', 'l'].contains(unit) ? 'ml' : 'g',
  );
}

List<FoodMeasure> measuresFor(FoodItem food) {
  final label = food.servingLabel.trim();
  final metric = metricOf(label);
  final result = <FoodMeasure>[];
  if (!_simple.hasMatch(label)) {
    final named = RegExp(
      r'^(\d+(?:[.,]\d+)?)(?:/(\d+))?\s+([^\d(]+)',
    ).firstMatch(label);
    final numerator =
        double.tryParse(named?[1]?.replaceAll(',', '.') ?? '') ?? 0;
    final denominator = double.tryParse(named?[2] ?? '1') ?? 0;
    if (named != null &&
        numerator > 0 &&
        denominator > 0 &&
        numerator.isFinite &&
        denominator.isFinite) {
      result.add(FoodMeasure(named[3]!.trim(), denominator / numerator));
    } else {
      result.add(const FoodMeasure('porsiyon', 1));
    }
  }
  if (metric == null) {
    return result.isEmpty ? [const FoodMeasure('porsiyon', 1)] : result;
  }
  result.add(FoodMeasure(metric.unit, 1 / metric.size));
  final portion = food.portionSize;
  if (portion != null && portion > 0 && portion.isFinite) {
    result.add(FoodMeasure('porsiyon', portion / metric.size));
  }
  void approximate(String name, double size) {
    if (!result.any((m) => m.label == name)) {
      result.add(FoodMeasure(name, size / metric.size, estimate: true));
    }
  }

  final slug = foodImageSlug(food.name);
  if (metric.unit == 'ml') {
    if (RegExp(r'(zeytinyagi|sirke|sos|yag$)').hasMatch(slug)) {
      approximate('çay kaşığı', 5);
      approximate('yemek kaşığı', 15);
    } else {
      approximate('bardak', 200);
    }
  } else if (RegExp(
    r'(nutella|cokokrem|cikolata_kremasi|findik_kremasi|fistik_ezmesi|cikolata_ezmesi|hazelnut_spread|yogurt)',
  ).hasMatch(slug)) {
    approximate('çay kaşığı', 5);
    approximate('yemek kaşığı', 15);
  } else if (slug.contains('pilav')) {
    approximate('yemek kaşığı', 15);
  }
  return result;
}

String? metricQuantity(String label, double amount) {
  final metric = metricOf(label);
  if (metric == null ||
      (!_simple.hasMatch(label.trim()) && amount == amount.roundToDouble())) {
    return null;
  }
  return '${quantity(metric.size * amount)} ${metric.unit}';
}

String servingText(String label, double amount) =>
    metricQuantity(label, amount) ?? '${quantity(amount)} × $label';
