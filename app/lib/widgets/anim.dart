import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

bool reduceMotion(BuildContext c) => MediaQuery.maybeOf(c)?.disableAnimations ?? false;

/// Fades and slides its child up. Use [delayMs] to stagger a list.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.delayMs = 0, this.dy = 16, this.durationMs = 450});
  final Widget child;
  final int delayMs, durationMs;
  final double dy;
  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: widget.durationMs));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (widget.delayMs <= 0) {
      _c.forward();
    } else {
      _t = Timer(Duration(milliseconds: widget.delayMs), () { if (mounted) _c.forward(); });
    }
  }

  @override
  void dispose() { _t?.cancel(); _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (_, child) => Opacity(opacity: _a.value, child: Transform.translate(offset: Offset(0, (1 - _a.value) * widget.dy), child: child)),
    );
  }
}

/// Number that counts up from zero when it first appears.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.format, this.style});
  final num value;
  final String Function(num)? format;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final f = format ?? (n) => n.round().toString();
    if (reduceMotion(context)) return Text(f(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(f(v), style: style),
    );
  }
}

/// Horizontal progress bar that grows to [fraction].
class GrowBar extends StatelessWidget {
  const GrowBar({super.key, required this.fraction, required this.color, required this.track, this.height = 10});
  final double fraction, height;
  final Color color, track;
  @override
  Widget build(BuildContext context) {
    final target = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height, color: track, alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: v, child: Container(color: color)),
        ),
      ),
    );
  }
}

/// Circular progress with a label in the middle.
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.fraction, required this.color, required this.track, required this.label, this.size = 84, this.labelStyle});
  final double fraction, size;
  final Color color, track;
  final String label;
  final TextStyle? labelStyle;
  @override
  Widget build(BuildContext context) {
    final target = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return SizedBox(
      width: size, height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: target),
        duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => CustomPaint(
          painter: _RingPainter(v, color, track, size * 0.14),
          child: Center(child: Text(label, style: labelStyle ?? const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track, this.stroke);
  final double v, stroke;
  final Color color, track;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final base = Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..color = track;
    final fg = Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..strokeCap = StrokeCap.round..color = color;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * v, false, fg);
  }
  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color || o.track != track;
}

/// Shrinks slightly while pressed. Wrap any tappable.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down && !reduceMotion(context) ? 0.96 : 1,
          duration: const Duration(milliseconds: 90),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Pulsing placeholder block shown while data loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius = 8});
  final double height, radius;
  final double? width;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  @override
  void initState() { super.initState(); _c.repeat(reverse: true); }
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.outlineVariant;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Opacity(
        opacity: 0.45 + 0.4 * _c.value,
        child: Container(height: widget.height, width: widget.width, decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(widget.radius))),
      ),
    );
  }
}
