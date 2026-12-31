import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import 'liquid_glass_surface.dart';

class LiquidGlassNavigationBar extends StatefulWidget {
  const LiquidGlassNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.onAddFood,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAddFood;

  @override
  State<LiquidGlassNavigationBar> createState() =>
      _LiquidGlassNavigationBarState();
}

class _LiquidGlassNavigationBarState extends State<LiquidGlassNavigationBar> {
  double? _dragPosition;

  /// Kept across rebuilds so the bar and the add button stay in one blur.
  final _backdropKey = BackdropKey();

  static const _labels = ['Ana Sayfa', 'Günlük', 'İlerleme', 'Tarifler'];
  static const _icons = [
    Icons.home_rounded,
    Icons.menu_book_rounded,
    Icons.show_chart_rounded,
    Icons.restaurant_menu_rounded,
  ];

  void _moveIndicator(Offset position, double width) {
    var destination = position.dx / width * _labels.length - 0.5;
    if (Directionality.of(context) == TextDirection.rtl) {
      destination = _labels.length - 1 - destination;
    }
    setState(() {
      _dragPosition = destination.clamp(0, _labels.length - 1).toDouble();
    });
  }

  void _dropIndicator() {
    final destination = _dragPosition?.round();
    setState(() => _dragPosition = null);
    if (destination != null && destination != widget.currentIndex) {
      widget.onSelect(destination);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion =
        context.select<AppState, bool>((s) => s.reduceMotion) ||
        MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final scaledLabelSize = MediaQuery.textScalerOf(context).scale(11);
    final extraLargeLabels =
        scaledLabelSize >= 11 * TextScaleOption.extraLarge.scale;
    final height = math.max(68.0, 36 + scaledLabelSize * 2.1);
    final accent = scheme.onPrimaryContainer;
    final position = _dragPosition ?? widget.currentIndex.toDouble();
    final highlightedIndex = position.round();

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: BackdropGroup(
            backdropKey: _backdropKey,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: LiquidGlassSurface(
                    blursBackdrop: true,
                    duration: duration,
                    child: SizedBox(
                      height: height,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: LayoutBuilder(
                          builder: (context, bounds) {
                            final itemWidth = bounds.maxWidth / _labels.length;
                            return Listener(
                              onPointerCancel: (_) =>
                                  setState(() => _dragPosition = null),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onHorizontalDragStart: (details) =>
                                    _moveIndicator(
                                      details.localPosition,
                                      bounds.maxWidth,
                                    ),
                                onHorizontalDragUpdate: (details) =>
                                    _moveIndicator(
                                      details.localPosition,
                                      bounds.maxWidth,
                                    ),
                                onHorizontalDragEnd: (_) => _dropIndicator(),
                                onHorizontalDragCancel: () =>
                                    setState(() => _dragPosition = null),
                                child: Stack(
                                  children: [
                                    if (position < _labels.length)
                                      TweenAnimationBuilder<double>(
                                        tween: Tween(end: position),
                                        duration: _dragPosition == null
                                            ? duration
                                            : Duration.zero,
                                        curve: Curves.easeOutCubic,
                                        builder: (context, value, child) =>
                                            PositionedDirectional(
                                              start: itemWidth * value,
                                              top: 1,
                                              bottom: 1,
                                              width: itemWidth,
                                              child: IgnorePointer(
                                                key: const ValueKey(
                                                  'navigation-glass-indicator',
                                                ),
                                                child: AnimatedContainer(
                                                  duration: duration,
                                                  curve: Curves.easeOutCubic,
                                                  transformAlignment:
                                                      Alignment.center,
                                                  transform:
                                                      Matrix4.diagonal3Values(
                                                        _dragPosition != null &&
                                                                !reduceMotion
                                                            ? 1.06
                                                            : 1,
                                                        _dragPosition != null &&
                                                                !reduceMotion
                                                            ? 0.97
                                                            : 1,
                                                        1,
                                                      ),
                                                  child: LiquidGlassSurface(
                                                    duration: duration,
                                                    droplet: true,
                                                    child:
                                                        const SizedBox.expand(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                      ),
                                    Row(
                                      children: [
                                        for (
                                          var index = 0;
                                          index < _labels.length;
                                          index++
                                        )
                                          Expanded(
                                            child: Semantics(
                                              selected:
                                                  widget.currentIndex == index,
                                              button: true,
                                              label: _labels[index],
                                              child: Tooltip(
                                                message: _labels[index],
                                                child: InkWell(
                                                  excludeFromSemantics: true,
                                                  borderRadius:
                                                      BorderRadius.circular(40),
                                                  onTap: () =>
                                                      widget.onSelect(index),
                                                  child: ExcludeSemantics(
                                                    child: Column(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      children: [
                                                        Icon(
                                                          _icons[index],
                                                          size: 22,
                                                          color:
                                                              highlightedIndex ==
                                                                  index
                                                              ? accent
                                                              : scheme
                                                                    .onSurfaceVariant,
                                                        ),
                                                        const SizedBox(
                                                          height: 3,
                                                        ),
                                                        Padding(
                                                          padding:
                                                              extraLargeLabels &&
                                                                  index == 0
                                                              ? const EdgeInsets.symmetric(
                                                                  horizontal: 6,
                                                                )
                                                              : EdgeInsets.zero,
                                                          child: Text(
                                                            _labels[index],
                                                            maxLines: 2,
                                                            textAlign: TextAlign
                                                                .center,
                                                            style: theme
                                                                .textTheme
                                                                .labelSmall
                                                                ?.copyWith(
                                                                  fontSize: 11,
                                                                  height: 1.05,
                                                                  color:
                                                                      highlightedIndex ==
                                                                          index
                                                                      ? accent
                                                                      : scheme
                                                                            .onSurfaceVariant,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                LiquidGlassSurface(
                  blursBackdrop: true,
                  duration: duration,
                  child: SizedBox.square(
                    dimension: 60,
                    child: IconButton(
                      tooltip: 'Yiyecek ekle',
                      onPressed: widget.onAddFood,
                      style: IconButton.styleFrom(foregroundColor: accent),
                      icon: const Icon(Icons.add_rounded, size: 28),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
