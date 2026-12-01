import 'package:flutter/material.dart';

import 'liquid_glass_surface.dart';

/// The shared glass card used throughout Denge
/// for grouping content on Home, Diary, Progress, Recipes, Profile, etc.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return LiquidGlassSurface(
      borderRadius: 24,
      child: onTap == null
          ? content
          : InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: onTap,
              child: content,
            ),
    );
  }
}
