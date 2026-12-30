import 'dart:convert';
import 'models.dart';

/// Offline product snapshot. A custom product resolves to its current version
/// before display, so updates and removals are respected.
class RecentProduct {
  const RecentProduct(this.code, this.food, {this.customId, this.amount = 1});
  final double amount;
  final String code;
  final FoodItem food;
  final String? customId;
  // Favorites also include catalog foods, which have no barcode.
  FoodLogSource get source => customId != null
      ? FoodLogSource.custom
      : code.isEmpty
      ? FoodLogSource.catalog
      : FoodLogSource.barcode;
  String? get sourceRef => customId ?? (code.isEmpty ? null : code);
  String get identity => jsonEncode([
    source.name,
    sourceRef,
    if (sourceRef == null) ...[food.name, food.brand, food.servingLabel],
  ]);
  String encode() => jsonEncode({
    'amount': amount,
    'code': code,
    'custom': customId,
    'name': food.name,
    'brand': food.brand,
    'basis': food.servingLabel,
    'portion': food.portionSize,
    'image': food.imageUrl,
    'kcal': food.kcalPerServing,
    if (food.nutritionSourceId != null)
      'nutritionSourceId': food.nutritionSourceId,
    'protein': food.proteinG,
    'carbs': food.carbsG,
    'fat': food.fatG,
  });
  static RecentProduct? decode(String value) {
    try {
      final data = jsonDecode(value) as Map<String, dynamic>;
      return RecentProduct(
        data['code'] as String,
        FoodItem(
          name: data['name'] as String,
          brand: data['brand'] as String,
          servingLabel: data['basis'] as String,
          imageUrl: data['image'] as String?,
          portionSize: (data['portion'] as num?)?.toDouble(),
          caloriesPer100g: data['kcal'] as num,
          nutritionSourceId: data['nutritionSourceId'] as int?,
          proteinG: (data['protein'] as num).toDouble(),
          carbsG: (data['carbs'] as num).toDouble(),
          fatG: (data['fat'] as num).toDouble(),
        ),
        amount: switch (data['amount']) {
          num n when n > 0 && n.isFinite => n.toDouble(),
          _ => 1,
        },
        customId: data['custom'] as String?,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}
