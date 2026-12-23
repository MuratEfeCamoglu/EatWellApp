import 'package:flutter/material.dart';

import 'liquid_glass_surface.dart';

/// Shared modal chrome. Content scrolls when the keyboard or large text
/// leaves too little room, while the route retains its normal dismissal rules.
class LiquidGlassDialog extends StatelessWidget {
  const LiquidGlassDialog({
    super.key,
    required this.child,
    this.maxWidth = 400,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    constraints: BoxConstraints(maxWidth: maxWidth),
    child: LiquidGlassSurface(
      blursBackdrop: true,
      borderRadius: 32,
      child: SingleChildScrollView(padding: padding, child: child),
    ),
  );
}

/// A glass replacement for confirmation and information alerts.
class LiquidGlassAlertDialog extends StatelessWidget {
  const LiquidGlassAlertDialog({
    super.key,
    required this.title,
    this.icon,
    this.content,
    this.actions = const [],
  });

  final Widget title;
  final Widget? icon;
  final Widget? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LiquidGlassDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (icon != null) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LiquidGlassSurface(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: IconTheme(
                    data: IconThemeData(
                      color: theme.colorScheme.primary,
                      size: 24,
                    ),
                    child: icon!,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Semantics(
            header: true,
            child: DefaultTextStyle(
              style: theme.textTheme.titleLarge!.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
              child: title,
            ),
          ),
          if (content != null) ...[
            const SizedBox(height: 12),
            DefaultTextStyle(
              style: theme.textTheme.bodyLarge!,
              child: content!,
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

/// Floating sheet with a single scroll viewport and a glass drag handle.
Future<T?> showLiquidGlassBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool showDragHandle = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  showDragHandle: false,
  clipBehavior: Clip.none,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        12,
        12,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: LiquidGlassSurface(
        blursBackdrop: true,
        borderRadius: 28,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                MediaQuery.sizeOf(context).height *
                (isScrollControlled ? 0.88 : 0.75),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showDragHandle)
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 8),
                  child: ExcludeSemantics(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              Flexible(child: SingleChildScrollView(child: builder(context))),
            ],
          ),
        ),
      ),
    ),
  ),
);
