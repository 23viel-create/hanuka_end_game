import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Lightweight looping fireworks + twinkling sparkles (CustomPainter +
/// AnimationController; no packages).
///
/// Set [Fireworks.enabled] to false (e.g. in widget tests) or turn on the
/// system "reduce animations" setting to get a single static frame instead
/// of a never-ending animation, so `pumpAndSettle` still settles.
class Fireworks extends StatefulWidget {
  const Fireworks({super.key});

  /// Global switch, mainly for tests.
  static bool enabled = true;

  /// Length of one fireworks cycle.
  static const Duration cycle = Duration(milliseconds: 2800);

  /// Frame shown when animation is disabled.
  static const double staticFrame = 0.32;

  @override
  State<Fireworks> createState() => _FireworksState();
}

class _FireworksState extends State<Fireworks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Fireworks.cycle,
    value: Fireworks.staticFrame,
  );
  late final List<_Burst> _bursts = _Burst.generate(Random(1225));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate =
        Fireworks.enabled && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
      _controller.value = Fireworks.staticFrame;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _FireworksPainter(_controller, _bursts),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _Burst {
  const _Burst({
    required this.center,
    required this.color,
    required this.delay,
    required this.particles,
    required this.radius,
  });

  /// Fractions of the canvas size.
  final Offset center;
  final Color color;

  /// Start within the cycle, 0..1.
  final double delay;
  final int particles;

  /// Fraction of the canvas' shortest side.
  final double radius;

  static const _colors = [
    AppColors.gold,
    Color(0xFFFFFFFF),
    Color(0xFF7FC8FF),
    Color(0xFFFF8A65),
    Color(0xFFFF6FB5),
    Color(0xFFB9F6CA),
  ];

  static List<_Burst> generate(Random random) => [
    for (var i = 0; i < 7; i++)
      _Burst(
        center: Offset(
          0.15 + random.nextDouble() * 0.7,
          0.08 + random.nextDouble() * 0.45,
        ),
        color: _colors[i % _colors.length],
        delay: i / 7 + random.nextDouble() * 0.08,
        particles: 18 + random.nextInt(10),
        radius: 0.18 + random.nextDouble() * 0.12,
      ),
  ];
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.animation, this.bursts) : super(repaint: animation);

  final Animation<double> animation;
  final List<_Burst> bursts;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final shortest = size.shortestSide;
    final dot = Paint()..style = PaintingStyle.fill;
    final trail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;

    for (final burst in bursts) {
      // Each burst is visible for 70% of the cycle, staggered by its delay.
      final local = (t - burst.delay) % 1.0;
      if (local > 0.7) continue;
      final q = local / 0.7;
      final ease = 1 - pow(1 - q, 3).toDouble();
      final fade = (1 - q).clamp(0.0, 1.0);
      final origin = Offset(
        burst.center.dx * size.width,
        burst.center.dy * size.height,
      );
      final reach = burst.radius * shortest * ease;
      final gravity = 40 * q * q;

      for (var i = 0; i < burst.particles; i++) {
        final angle = 2 * pi * i / burst.particles;
        final dir = Offset(cos(angle), sin(angle));
        final head = origin + dir * reach + Offset(0, gravity);
        final tail = origin + dir * (reach * 0.72) + Offset(0, gravity * 0.8);
        trail.color = burst.color.withValues(alpha: fade * 0.55);
        canvas.drawLine(tail, head, trail);
        dot.color = burst.color.withValues(alpha: fade);
        canvas.drawCircle(head, 2.8 * (1 - q * 0.5), dot);
      }
      // Bright core flash at the start of each burst.
      if (q < 0.18) {
        dot.color = Colors.white.withValues(alpha: 1 - q / 0.18);
        canvas.drawCircle(origin, 10 * (1 - q / 0.18) + 2, dot);
      }
    }

    // Twinkling sparkles scattered over the whole screen.
    final random = Random(7);
    for (var i = 0; i < 40; i++) {
      final p = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      final phase = random.nextDouble();
      final twinkle = 0.5 + 0.5 * sin(2 * pi * (t * 2 + phase));
      dot.color = AppColors.lightGold.withValues(alpha: 0.15 + 0.6 * twinkle);
      canvas.drawCircle(p, 1.2 + 1.3 * twinkle, dot);
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => old.bursts != bursts;
}
