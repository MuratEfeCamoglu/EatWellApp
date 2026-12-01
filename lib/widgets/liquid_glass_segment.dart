import 'package:flutter/material.dart';

import 'liquid_glass_surface.dart';

/// Only the selected segment adds an optical layer over the shared track.
class LiquidGlassSegment extends StatelessWidget {
  const LiquidGlassSegment({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final button = InkWell(
      borderRadius: BorderRadius.circular(100),
      onTap: onTap,
      child: child,
    );
    return Semantics(
      selected: selected,
      child: selected
          ? LiquidGlassSurface(
              droplet: true,
              tint: Theme.of(context).colorScheme.primary,
              child: button,
            )
          : Material(type: MaterialType.transparency, child: button),
    );
  }
}
