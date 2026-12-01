import 'package:flutter/material.dart';

import 'liquid_glass_surface.dart';

/// The rounded "back" icon button used at the top of most stack screens
/// (48x48, with the shared glass surface).
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.onPressed,
    this.icon = Icons.arrow_back_ios_new_rounded,
  });

  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassSurface(
      borderRadius: 16,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed ?? () => Navigator.of(context).maybePop(),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 20, color: scheme.onSurface),
        ),
      ),
    );
  }
}
