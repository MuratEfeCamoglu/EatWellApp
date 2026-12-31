import '../theme/app_colors.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Clips each optical filter to its own rounded surface so the rest of the screen
/// remains sharp. The shader is loaded once and has no continuously ticking loop.
class LiquidGlassSurface extends StatefulWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 160),
    this.droplet = false,
    this.pressScale = 1,
    this.borderRadius = 100,
    this.tint,
    this.showShadow = true,
    this.blursBackdrop = false,
  });

  final Widget child;
  final Duration duration;
  final bool droplet;
  final double pressScale;
  final double borderRadius;
  final Color? tint;

  /// Closely spaced surfaces can omit shadows to avoid dark seams between them.
  final bool showShadow;

  /// Blurs and refracts what lies behind. The GPU repeats this work for every
  /// surface on every frame, so only surfaces floating over moving or detailed
  /// content (navigation, sheets, dialogs) turn it on. On the plain page
  /// background a blur is invisible, and cards there leave it off.
  ///
  /// Surfaces inside a [BackdropGroup] share a single blur, which costs about
  /// as much as one of them. The refraction shader is skipped there, because it
  /// depends on each surface's position and would make sharing impossible.
  final bool blursBackdrop;

  @override
  State<LiquidGlassSurface> createState() => _LiquidGlassSurfaceState();
}

class _LiquidGlassSurfaceState extends State<LiquidGlassSurface> {
  static Future<ui.FragmentProgram>? _program;
  final _surfaceKey = GlobalKey();
  ui.FragmentShader? _shader;
  bool _shaderRequested = false;
  BackdropKey? _sharedBackdrop;
  final Set<ScrollPosition> _scrollPositions = {};
  Animation<double>? _routeAnimation;
  Rect? _shaderBounds;
  double? _shaderRadius;
  bool _geometryUpdateScheduled = false;
  bool _pressed = false;
  Alignment _light = Alignment.topLeft;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.blursBackdrop) return;
    _sharedBackdrop = BackdropGroup.of(context)?.backdropKey;
    if (_sharedBackdrop != null) return;
    _trackGeometry();
    if (!_shaderRequested && ui.ImageFilter.isShaderFilterSupported) {
      _shaderRequested = true;
      _loadShader();
    }
  }

  /// Keeps the refraction aligned while the route or an ancestor list moves.
  void _trackGeometry() {
    final animation = ModalRoute.of(context)?.animation;
    if (_routeAnimation != animation) {
      _routeAnimation?.removeListener(_scheduleGeometryUpdate);
      _routeAnimation = animation;
      animation?.addListener(_scheduleGeometryUpdate);
    }
    // Cards can belong to a horizontal list inside a vertical page.
    // Refraction must follow both scroll positions, not just the nearest one.
    Scrollable.maybeOf(context);
    final positions = <ScrollPosition>{};
    context.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        positions.add((element.state as ScrollableState).position);
      }
      return true;
    });
    for (final old in _scrollPositions.difference(positions)) {
      old.removeListener(_scheduleGeometryUpdate);
    }
    for (final added in positions.difference(_scrollPositions)) {
      added.addListener(_scheduleGeometryUpdate);
    }
    _scrollPositions
      ..clear()
      ..addAll(positions);
  }

  @override
  void didUpdateWidget(LiquidGlassSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.droplet != widget.droplet) {
      _shader?.setFloat(2, widget.droplet ? 0.28 : 0.16);
    }
  }

  void _scheduleGeometryUpdate() {
    if (!widget.blursBackdrop || !mounted || _geometryUpdateScheduled) return;
    _geometryUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _geometryUpdateScheduled = false;
      _updateShaderBounds();
    });
  }

  Future<void> _loadShader() async {
    try {
      final program = await (_program ??= ui.FragmentProgram.fromAsset(
        'shaders/navigation_glass.frag',
      ));
      if (!mounted) return;
      final shader = program.fragmentShader()
        ..setFloat(2, widget.droplet ? 0.28 : 0.16);
      setState(() => _shader = shader);
    } catch (error) {
      debugPrint('Liquid glass shader unavailable: $error');
    }
  }

  void _updateShaderBounds() {
    if (!mounted || _shader == null) return;
    final box = _surfaceKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) return;
    final screen = MediaQuery.sizeOf(context);
    if (screen.isEmpty) return;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final bounds = Rect.fromLTWH(
      rect.left / screen.width,
      rect.top / screen.height,
      rect.width / screen.width,
      rect.height / screen.height,
    );
    final cornerRadius = (widget.borderRadius / box.size.shortestSide).clamp(
      0.0,
      0.5,
    );
    if (bounds == _shaderBounds && cornerRadius == _shaderRadius) return;
    _shader!
      ..setFloat(3, bounds.left)
      ..setFloat(4, bounds.top)
      ..setFloat(5, bounds.width)
      ..setFloat(6, bounds.height)
      ..setFloat(7, cornerRadius);
    setState(() {
      _shaderBounds = bounds;
      _shaderRadius = cornerRadius;
    });
  }

  @override
  void dispose() {
    _routeAnimation?.removeListener(_scheduleGeometryUpdate);
    for (final position in _scrollPositions) {
      position.removeListener(_scheduleGeometryUpdate);
    }
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleGeometryUpdate();
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : widget.duration;
    Color tinted(Color color) => widget.tint == null
        ? color
        : Color.alphaBlend(widget.tint!.withValues(alpha: 0.10), color);
    final radius = BorderRadius.circular(widget.borderRadius);
    final filter = _shader == null || _shaderBounds == null
        ? ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12)
        : ui.ImageFilter.compose(
            outer: ui.ImageFilter.shader(_shader!),
            inner: ui.ImageFilter.blur(
              sigmaX: widget.droplet ? 2 : 8,
              sigmaY: widget.droplet ? 2 : 8,
            ),
          );

    return Listener(
      onPointerDown: (event) {
        final box = context.findRenderObject()! as RenderBox;
        setState(() {
          _pressed = true;
          _light = Alignment(
            (event.localPosition.dx / box.size.width * 2 - 1).clamp(-1, 1),
            (event.localPosition.dy / box.size.height * 2 - 1).clamp(-1, 1),
          );
        });
      },
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && duration != Duration.zero ? widget.pressScale : 1,
        duration: duration,
        curve: Curves.easeOutCubic,
        onEnd: _scheduleGeometryUpdate,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: widget.showShadow
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: widget.droplet ? 0.10 : (dark ? 0.24 : 0.10),
                      ),
                      blurRadius: widget.droplet ? 5 : 20,
                      offset: Offset(0, widget.droplet ? 2 : 5),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            key: _surfaceKey,
            borderRadius: radius,
            child: BackdropFilter(
              enabled: widget.blursBackdrop && !highContrast,
              backdropGroupKey: _sharedBackdrop,
              filter: filter,
              child: AnimatedContainer(
                duration: duration,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: highContrast ? scheme.surface : null,
                  gradient: highContrast
                      ? null
                      : LinearGradient(
                          begin: _light,
                          end: Alignment(-_light.x, -_light.y),
                          colors: [
                            tinted(
                              scheme.surface.withValues(
                                alpha: widget.droplet
                                    ? (dark ? 0.22 : 0.52)
                                    : (_pressed ? 0.90 : 0.78),
                              ),
                            ),
                            tinted(
                              (widget.droplet
                                      ? scheme.primaryContainer
                                      : scheme.surface)
                                  .withValues(
                                    alpha: widget.droplet ? 0.16 : 0.66,
                                  ),
                            ),
                            if (widget.droplet)
                              scheme.surface.withValues(
                                alpha: dark ? 0.30 : 0.60,
                              ),
                          ],
                        ),
                  border: Border.all(
                    color: highContrast
                        ? scheme.outline
                        : Colors.white.withValues(
                            alpha: widget.droplet
                                ? (dark ? 0.62 : 0.96)
                                : (_pressed
                                      ? 0.85
                                      : (dark
                                            ? context
                                                  .dengeColors
                                                  .darkGlassRimOpacity
                                            : 0.72)),
                          ),
                  ),
                ),
                child: CustomPaint(
                  foregroundPainter: widget.droplet && !highContrast
                      ? _DropletReflection(
                          radius: widget.borderRadius,
                          light: Colors.white.withValues(
                            alpha: dark ? 0.65 : 0.95,
                          ),
                          shadow: Colors.black.withValues(
                            alpha: dark ? 0.24 : 0.16,
                          ),
                        )
                      : null,
                  child: Material(
                    type: MaterialType.transparency,
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DropletReflection extends CustomPainter {
  const _DropletReflection({
    required this.light,
    required this.shadow,
    required this.radius,
  });

  final Color light;
  final Color shadow;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1.2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, light.withValues(alpha: 0.06), shadow, light],
        stops: const [0, 0.35, 0.75, 1],
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DropletReflection oldDelegate) =>
      light != oldDelegate.light ||
      shadow != oldDelegate.shadow ||
      radius != oldDelegate.radius;
}
