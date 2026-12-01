import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A rounded "tank" whose water level eases to [progress] (0–1) while two
/// sine waves roll continuously across its surface.
class WaterWaveBar extends StatefulWidget {
  const WaterWaveBar({
    super.key,
    required this.progress,
    required this.label,
    this.animate = true,
  });

  final double progress;
  final String label;
  final bool animate;

  @override
  State<WaterWaveBar> createState() => _WaterWaveBarState();
}

class _WaterWaveBarState extends State<WaterWaveBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncWave();
  }

  @override
  void didUpdateWidget(WaterWaveBar old) {
    super.didUpdateWidget(old);
    _syncWave();
  }

  void _syncWave() {
    final enabled =
        widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        widget.progress > 0;
    final period = Duration(milliseconds: widget.progress >= 1 ? 9600 : 2400);
    final periodChanged = _wave.duration != period;
    _wave.duration = period;
    if (enabled && (!_wave.isAnimating || periodChanged)) {
      _wave.repeat();
    } else if (!enabled && _wave.isAnimating) {
      _wave.stop();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.dengeColors;
    final theme = Theme.of(context);
    final reduceMotion =
        !widget.animate || MediaQuery.disableAnimationsOf(context);
    // Isolate the per-frame wave repaint from the rest of the home page.
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 48,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.progress.clamp(0.0, 1.0)),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, level, _) => CustomPaint(
              painter: _HorizontalWavePainter(
                level: level,
                animation: _wave,
                background: colors.waterContainer,
                color: colors.water,
              ),
              child: Center(
                child: Text(
                  widget.label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: level > 0.5 ? Colors.white : colors.water,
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

/// Fills the tank from the left up to [level], with a wavy vertical front
/// so the water edge looks like it's sloshing.
class _HorizontalWavePainter extends CustomPainter {
  _HorizontalWavePainter({
    required this.level,
    required this.animation,
    required this.background,
    required this.color,
  }) : super(repaint: animation);

  final double level;
  final Animation<double> animation;
  final Color background;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    if (level <= 0) return;
    final phase = animation.value * 2 * math.pi;

    void wave(double amplitude, double shift, Color c) {
      final front = size.width * level;
      final path = Path()..moveTo(0, 0);
      for (double y = 0; y <= size.height; y += 2) {
        final x =
            front +
            (level >= 1
                ? 0
                : amplitude *
                      math.sin(y / size.height * 2 * math.pi + phase + shift));
        path.lineTo(x, y);
      }
      path
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = c);
    }

    wave(6, math.pi, color.withValues(alpha: 0.45));
    wave(4, 0, color);
    if (level > 0.9) {
      _paintFullSurface(canvas, size, phase, ((level - 0.9) * 10).clamp(0, 1));
    }
  }

  void _paintFullSurface(
    Canvas canvas,
    Size size,
    double phase,
    double opacity,
  ) {
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * level, size.height));

    void surfaceWave(
      double height,
      double amplitude,
      double shift,
      double alpha,
    ) {
      final path = Path()..moveTo(0, 0);
      for (double x = 0; x <= size.width + 4; x += 4) {
        final y =
            size.height * height +
            math.sin(x / size.width * 2 * math.pi + phase * 2 + shift) *
                amplitude;
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, 0)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = Colors.white.withValues(alpha: alpha * opacity),
      );
    }

    surfaceWave(0.30, 3.8, math.pi, 0.07);
    surfaceWave(0.18, 2.4, 0, 0.11);

    // A short light pass followed by a longer pause keeps the surface calm.
    final lightProgress = phase / (2 * math.pi) / 0.34;
    if (lightProgress <= 1) {
      final width = size.width * 0.26;
      final center = -width + lightProgress * (size.width + width * 2);
      final rect = Rect.fromLTWH(center - width / 2, 0, width, size.height);
      final paint = Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.14 * opacity),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(rect);
      canvas.drawRect(rect, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HorizontalWavePainter old) =>
      old.level != level ||
      old.animation != animation ||
      old.color != color ||
      old.background != background;
}
