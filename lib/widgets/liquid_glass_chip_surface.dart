import 'package:flutter/material.dart';

import 'liquid_glass_surface.dart';

/// Lets a Material chip keep its interaction and semantics while glass owns
/// the background, including the padded touch target around the chip.
class LiquidGlassChipSurface extends StatelessWidget {
  const LiquidGlassChipSurface({
    super.key,
    required this.child,
    this.selected = false,
  });

  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LiquidGlassSurface(
      showShadow: false,
      droplet: selected,
      tint: selected ? theme.colorScheme.primary : null,
      child: Theme(
        data: theme.copyWith(
          canvasColor: Colors.transparent,
          chipTheme: theme.chipTheme.copyWith(
            color: const WidgetStatePropertyAll(Colors.transparent),
            elevation: 0,
            pressElevation: 0,
          ),
        ),
        child: child,
      ),
    );
  }
}
