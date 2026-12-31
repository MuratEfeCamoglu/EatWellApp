import 'package:flutter/material.dart';

import '../data/models.dart';

/// Rounded square photo of [food], falling back to its tinted icon when no
/// bundled image exists (e.g. barcode-catalog products).
class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    required this.food,
    required this.size,
    required this.radius,
    required this.bg,
    required this.fg,
  });

  final FoodItem food;
  final double size;
  final double radius;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final remote = Uri.tryParse(food.imageUrl ?? '');
    final local = Image.asset(
      food.imageAsset,
      fit: BoxFit.cover,
      cacheWidth: (size * dpr).round(),
      errorBuilder: (context, _, _) =>
          Icon(food.icon, color: fg, size: size * 0.5),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: bg,
        child:
            remote != null && remote.scheme == 'https' && remote.host.isNotEmpty
            ? ColoredBox(
                color: Colors.white,
                child: Image.network(
                  remote.toString(),
                  fit: BoxFit.contain,
                  cacheWidth: (size * dpr).round(),
                  errorBuilder: (context, _, _) =>
                      ColoredBox(color: bg, child: local),
                  frameBuilder: (context, image, frame, sync) =>
                      sync || frame != null
                      ? image
                      : ColoredBox(color: bg, child: local),
                ),
              )
            : local,
      ),
    );
  }
}
