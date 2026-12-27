import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'liquid_glass_surface.dart';
import 'liquid_glass_segment.dart';

/// One moving lens. Wider labels get more room without hiding shorter ones.
class GlassChoiceBar extends StatelessWidget {
  const GlassChoiceBar({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w800,
      fontSize: 13,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final motion = !MediaQuery.disableAnimationsOf(context);
    final widths = labels.map((s) {
      final painter = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final width = math.max(48.0, painter.width.ceil() + 16.0);
      painter.dispose();
      return width;
    }).toList();
    return LayoutBuilder(
      builder: (context, box) {
        final available = box.maxWidth - 6;
        final total = widths.reduce((a, b) => a + b);
        final extra = math.max(0.0, (available - total) / labels.length);
        final edges = <double>[0];
        for (final w in widths) {
          edges.add(edges.last + w + extra);
        }
        final height = math.max(40.0, scaler.scale(13) * 1.6 + 14);
        if (total > available) {
          return Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              runSpacing: 4,
              children: [
                for (int i = 0; i < labels.length; i++)
                  LiquidGlassSegment(
                    selected: i == index,
                    onTap: () => onChanged(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 11,
                      ),
                      child: Text(
                        labels[i],
                        textAlign: TextAlign.center,
                        style: style.copyWith(
                          color: i == index
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }
        void select(Offset pos) {
          final i = edges.skip(1).toList().indexWhere((x) => x > pos.dx);
          final next = i < 0 ? labels.length - 1 : i;
          if (next != index) onChanged(next);
        }

        return DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: 0.055),
            borderRadius: BorderRadius.circular(60),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: GestureDetector(
              onHorizontalDragUpdate: (d) => select(d.localPosition),
              child: SizedBox(
                width: edges.last,
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedPositioned(
                      duration: motion
                          ? const Duration(milliseconds: 230)
                          : Duration.zero,
                      curve: Curves.easeOutCubic,
                      top: 0,
                      bottom: 0,
                      left: edges[index],
                      width: widths[index] + extra,
                      child: IgnorePointer(
                        child: LiquidGlassSurface(
                          droplet: true,
                          tint: scheme.primary,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                    for (int i = 0; i < labels.length; i++)
                      Positioned(
                        left: edges[i],
                        top: 0,
                        bottom: 0,
                        width: widths[i] + extra,
                        child: Semantics(
                          selected: i == index,
                          button: true,
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(60),
                              onTap: () => onChanged(i),
                              child: Center(
                                child: Text(
                                  labels[i],
                                  style: style.copyWith(
                                    color: i == index
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
