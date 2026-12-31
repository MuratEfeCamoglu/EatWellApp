import 'package:denge/data/mock_data.dart';
import 'package:flutter_test/flutter_test.dart';

/// `caloriesPer100g` and the macros hold the values of one `servingLabel`
/// portion. Entering per-100 g numbers for a small portion is easy to miss,
/// so these tests check the portion against its own weight.
void main() {
  final weight = RegExp(r'\((\d+) g\)');

  test('a portion never holds more macros than its own weight', () {
    final wrong = <String>[];
    var checked = 0;
    for (final food in MockData.searchResults) {
      final match = weight.firstMatch(food.servingLabel);
      if (match == null) continue;
      checked++;
      final grams = double.parse(match[1]!);
      final macros = food.proteinG + food.carbsG + food.fatG;
      if (macros > grams) {
        wrong.add('${food.name}: $macros g macros in $grams g');
      }
    }
    expect(checked, greaterThan(100));
    expect(wrong, isEmpty);
  });

  test('foods use portion values, not per-100 g values', () {
    int kcal(String name) => MockData.searchResults
        .singleWhere((food) => food.name == name)
        .caloriesPer100g
        .round();

    expect(kcal('Kaşar Peyniri'), 74);
    expect(kcal('Beyaz Peynir'), 79);
    expect(kcal('Sucuk (Izgara)'), 175);
    expect(kcal('Baklava'), 257);
    expect(kcal('Fıstık Ezmesi'), 94);
    expect(kcal('Zeytin (Siyah)'), 35);
    expect(kcal('Yeşil Zeytin'), 58);
    expect(kcal('Hellim Peyniri (Izgara)'), 192);
    // Portions above 100 g were too low for the same reason.
    expect(kcal('Menemen'), 240);
  });
}
