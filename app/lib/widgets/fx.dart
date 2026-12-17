import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Circular progress ring with content in the middle.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.value,
    required this.child,
    this.size = 120,
    this.stroke = 12,
    this.color = AppColors.accent,
    this.trackColor,
  });

  final double value;
  final Widget child;
  final double size;
  final double stroke;
  final Color color;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: v,
              strokeWidth: stroke,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: trackColor ?? color.withValues(alpha: 0.15),
            ),
            Padding(
              padding: EdgeInsets.all(stroke + 6),
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small orange pill showing earned XP, e.g. "+40 XP".
class XpBadge extends StatelessWidget {
  const XpBadge(this.xp, {super.key});

  final int xp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt_rounded, size: 18, color: AppColors.accent),
          const SizedBox(width: 4),
          Text('+$xp XP',
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.accentInk)),
        ],
      ),
    );
  }
}

/// A one-off burst of falling confetti drawn over its child.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, required this.child, this.play = true});

  final Widget child;
  final bool play;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600));
  late final List<_Piece> _pieces;

  static const _colors = [
    AppColors.accent,
    Color(0xFFFFB37A),
    Color(0xFF7B61C9),
    Color(0xFF3E6FD8),
    AppColors.success,
    Color(0xFFFFD166),
  ];

  @override
  void initState() {
    super.initState();
    final r = Random(7);
    _pieces = [
      for (var i = 0; i < 70; i++)
        _Piece(
          x: r.nextDouble(),
          delay: r.nextDouble() * 0.35,
          speed: 0.6 + r.nextDouble() * 0.6,
          drift: (r.nextDouble() - 0.5) * 0.25,
          spin: (r.nextDouble() - 0.5) * 12,
          size: 6 + r.nextDouble() * 6,
          color: _colors[i % _colors.length],
        ),
    ];
    if (widget.play) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => _c.isAnimating
                  ? CustomPaint(painter: _ConfettiPainter(_pieces, _c.value))
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}

class _Piece {
  _Piece({
    required this.x,
    required this.delay,
    required this.speed,
    required this.drift,
    required this.spin,
    required this.size,
    required this.color,
  });

  final double x, delay, speed, drift, spin, size;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final y = -20 + local * p.speed * (size.height + 40);
      final x = (p.x + p.drift * local) * size.width;
      final opacity = local > 0.8 ? (1 - local) / 0.2 : 1.0;
      paint.color = p.color.withValues(alpha: opacity);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * local);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset.zero, width: p.size, height: p.size * 0.55),
            const Radius.circular(2)),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Big result header used at the end of a session: ring, title, XP.
class ResultHeader extends StatelessWidget {
  const ResultHeader({
    super.key,
    required this.correct,
    required this.total,
    required this.title,
    required this.message,
    this.xp,
    this.extra,
  });

  final int correct;
  final int total;
  final String title;
  final String message;
  final int? xp;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = total == 0 ? 0.0 : correct / total;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: softShadow(context),
      ),
      child: Column(
        children: [
          ScoreRing(
            value: pct,
            size: 132,
            color: AppColors.ink,
            trackColor: Colors.white.withValues(alpha: 0.5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${(pct * 100).round()}%',
                    style: theme.textTheme.headlineMedium?.copyWith(
                        color: AppColors.ink, fontWeight: FontWeight.w800)),
                Text('$correct / $total',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.inkSoft)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(color: AppColors.ink)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppColors.inkSoft)),
          if (xp != null || extra != null) ...[
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (xp != null) XpBadge(xp!),
                ?extra,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Encouraging title for a score.
String resultTitle(double pct) => pct >= 0.9
    ? 'Outstanding!'
    : pct >= 0.75
        ? 'Great work!'
        : pct >= 0.5
            ? 'Good effort'
            : 'Keep going';
