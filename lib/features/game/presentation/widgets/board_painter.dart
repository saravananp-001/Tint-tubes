import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/cosmetics.dart';
import '../../domain/tube_rules.dart';
import 'board_layout.dart';

/// A pour in progress. The model is already updated when this exists; the
/// painter uses it to show the liquid still on its way.
class PourAnimation {
  const PourAnimation(this.from, this.to, this.color, this.count);
  final int from, to, color, count;
}

class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.tubes,
    required this.selected,
    required this.previousSelected,
    required this.pour,
    required this.hint,
    required this.pourProgress,
    required this.selectProgress,
    this.tubeStyle = TubeStyle.classic,
    this.colorBlind = false,
    this.hidden,
  }) : super(repaint: Listenable.merge([pourProgress, selectProgress]));

  final Tubes tubes;
  final int? selected, previousSelected;
  final PourAnimation? pour;
  final List<int>? hint;
  final Animation<double> pourProgress, selectProgress;
  final TubeStyle tubeStyle;

  /// Draws a letter on each unit of liquid so colours differ by shape too.
  final bool colorBlind;

  /// On hidden-colour levels: how many units at the bottom of each tube are
  /// still unknown. Null on ordinary levels.
  final List<int>? hidden;

  /// Phases of a pour as fractions of the animation: the tube travels and
  /// tilts until [flowStart], liquid flows until [flowEnd], then it returns.
  static const flowStart = 0.3, flowEnd = 0.72;

  /// Colour id used for liquid that has not been revealed yet.
  static const _unknown = -1;

  static const _letters = 'ABCDEFGHIJKL';

  int _hiddenIn(int i) {
    final h = hidden;
    return h == null || i >= h.length ? 0 : h[i];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final lay = BoardLayout.compute(size, tubes.length);
    final p = pour;
    final t = pourProgress.value;
    final flow = p == null
        ? 1.0
        : ((t - flowStart) / (flowEnd - flowStart)).clamp(0.0, 1.0);

    for (var i = 0; i < tubes.length; i++) {
      if (p != null && i == p.from) continue;
      var dy = 0.0;
      if (i == selected) dy = -lay.lift * selectProgress.value;
      if (i == previousSelected) dy = -lay.lift * (1 - selectProgress.value);
      final segs = _segments(tubes[i], _hiddenIn(i));
      final receiving = p != null && i == p.to;
      if (receiving) {
        segs.last = (segs.last.$1, segs.last.$2 - p.count * (1 - flow));
      }
      // A finished tube is corked and gets a gold star; one that was just
      // filled gets them while the pouring tube travels home.
      var bloom = isComplete(tubes[i]) ? 1.0 : 0.0;
      if (receiving && bloom > 0) {
        bloom = ((t - flowEnd) / (1 - flowEnd)).clamp(0.0, 1.0);
      }
      _drawTube(
        canvas,
        lay.rects[i].translate(0, dy),
        segs,
        sealed: bloom,
        glow: hint != null && hint!.contains(i),
        wave: receiving ? lay.tubeWidth * 0.045 * _fizz(t, flow) : 0,
        wavePhase: t * 40,
      );
    }

    if (p != null) _drawPouringTube(canvas, lay, p, t, flow);
  }

  void _drawPouringTube(
    Canvas canvas,
    BoardLayout lay,
    PourAnimation p,
    double t,
    double flow,
  ) {
    final s = lay.rects[p.from], d = lay.rects[p.to];
    final w = lay.tubeWidth;
    final dir = d.center.dx >= s.center.dx ? 1.0 : -1.0;
    final travel = t < flowStart
        ? Curves.easeInOut.transform(t / flowStart)
        : (t > flowEnd
              ? 1 - Curves.easeInOut.transform((t - flowEnd) / (1 - flowEnd))
              : 1.0);
    final home = t > flowEnd ? s : s.translate(0, -lay.lift);
    final pivotHome = dir > 0 ? home.topRight : home.topLeft;
    final pivotDest = Offset(d.center.dx - dir * w * 0.2, d.top - w * 0.45);
    final pivot = Offset.lerp(pivotHome, pivotDest, travel)!;
    // Tips past level as it empties, so the mouth ends up pointing down.
    final angle = dir * travel * (1.0 + 0.75 * flow);

    final fizz = _fizz(t, flow);
    if (fizz > 0) {
      final unit = d.height * _fillFraction / kTubeCapacity;
      final level = tubes[p.to].length - p.count * (1 - flow);
      final surface = Offset(d.center.dx, d.bottom - level * unit);
      _drawBubbles(canvas, d, surface, level * unit, t, fizz);
      if (flow > 0 && flow < 1) {
        _drawStream(canvas, pivotDest, surface, w, dir, flow, p.color, t);
      }
    }

    final segs = _segments(tubes[p.from], _hiddenIn(p.from));
    final remaining = p.count * (1 - flow);
    if (remaining > 0) {
      if (segs.isNotEmpty && segs.last.$1 == p.color) {
        segs.last = (p.color, segs.last.$2 + remaining);
      } else {
        segs.add((p.color, remaining));
      }
    }
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(angle);
    canvas.translate(-pivotHome.dx, -pivotHome.dy);
    if (flow > 0 && flow < 1) {
      // Liquid running along the lower wall to the lip.
      final run = min(min(flow, 1 - flow) / 0.14, 1.0);
      final inner = home.width * (0.1 + 0.1 * run);
      canvas.save();
      canvas.clipPath(Path.from(tubeStyle.body(home))..close());
      canvas.drawRect(
        dir > 0
            ? Rect.fromLTRB(
                home.right - inner,
                home.top,
                home.right,
                home.bottom,
              )
            : Rect.fromLTRB(
                home.left,
                home.top,
                home.left + inner,
                home.bottom,
              ),
        Paint()..color = AppColors.liquids[p.color],
      );
      canvas.restore();
    }
    _drawTube(canvas, home, segs, tilt: angle);
    canvas.restore();
  }

  /// How lively the receiving tube is: rises as the liquid starts to land
  /// and dies away shortly after it stops.
  static double _fizz(double t, double flow) {
    if (flow <= 0) return 0;
    if (flow < 1) return min(1, flow * 8);
    return (1 - (t - flowEnd) / (1 - flowEnd) * 2.5).clamp(0.0, 1.0);
  }

  static double _frac(double v) => v - v.floorToDouble();

  /// The falling liquid: a curved stream that starts at the lip, thins out
  /// as it falls and splashes where it lands.
  void _drawStream(
    Canvas canvas,
    Offset lip,
    Offset land,
    double w,
    double dir,
    double flow,
    int color,
    double t,
  ) {
    final base = AppColors.liquids[color];
    final full = Path()
      ..moveTo(lip.dx, lip.dy)
      ..quadraticBezierTo(
        land.dx + dir * w * 0.02,
        lip.dy + w * 0.05,
        land.dx + sin(t * 60) * w * 0.012,
        land.dy,
      );
    // The head of the stream falls first and its tail leaves the lip last.
    const edge = 0.14;
    final metric = full.computeMetrics().first;
    final from = flow > 1 - edge ? (flow - (1 - edge)) / edge : 0.0;
    final to = flow < edge ? flow / edge : 1.0;
    final path = metric.extractPath(metric.length * from, metric.length * to);
    final strength = min(min(flow, 1 - flow) / edge, 1.0);
    final width = w * (0.09 + 0.08 * strength);
    canvas.drawPath(
      path,
      Paint()
        ..color = base
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path.shift(Offset(-width * 0.2, 0)),
      Paint()
        ..color = Color.lerp(base, Colors.white, 0.55)!.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.22
        ..strokeCap = StrokeCap.round,
    );

    if (to < 1) return;
    // Droplets thrown up where the stream hits the surface.
    final drop = Paint()..color = Color.lerp(base, Colors.white, 0.25)!;
    for (var k = 0; k < 6; k++) {
      final phase = _frac(t * 9 + k * 0.31);
      final side = k.isEven ? 1.0 : -1.0;
      final reach = (0.08 + 0.26 * _frac(k * 0.47 + 0.2)) * phase;
      canvas.drawCircle(
        land + Offset(side * w * reach, -sin(pi * phase) * w * 0.32),
        w * 0.035 * (1 - phase) * strength,
        drop,
      );
    }
  }

  /// Air carried down by the stream: bubbles that rise to the surface and
  /// a little foam on top.
  void _drawBubbles(
    Canvas canvas,
    Rect tube,
    Offset surface,
    double liquidHeight,
    double t,
    double strength,
  ) {
    final w = tube.width;
    final depth = min(liquidHeight, w * 1.7);
    if (depth <= 0) return;
    canvas.save();
    canvas.clipPath(Path.from(tubeStyle.body(tube))..close());
    final fill = Paint();
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.8, w * 0.012);
    for (var i = 0; i < 11; i++) {
      final phase = _frac(t * 4.5 + i * 0.37);
      final start = depth * (0.35 + 0.65 * _frac(i * 0.61));
      final radius = w * (0.028 + 0.04 * _frac(i * 0.77));
      final c = Offset(
        surface.dx + w * (0.3 * sin(i * 2.4) + 0.05 * sin(phase * 9 + i)),
        surface.dy + radius + start * (1 - phase),
      );
      final alpha = sin(pi * phase) * strength;
      canvas.drawCircle(
        c,
        radius,
        fill..color = Colors.white.withValues(alpha: 0.22 * alpha),
      );
      canvas.drawCircle(
        c,
        radius,
        ring..color = Colors.white.withValues(alpha: 0.6 * alpha),
      );
    }
    // Foam.
    for (var i = 0; i < 6; i++) {
      final pulse = 0.6 + 0.4 * sin(t * 50 + i * 1.7);
      canvas.drawCircle(
        surface + Offset(w * 0.36 * sin(i * 1.9 + 0.4), w * 0.02),
        w * 0.05 * pulse,
        fill..color = Colors.white.withValues(alpha: 0.5 * strength),
      );
    }
    canvas.restore();
  }

  /// The mark on a finished tube: a cork that drops in, then a gold star
  /// that pops up on it. [t] runs from 0 (just finished) to 1 (settled).
  void _drawSeal(Canvas canvas, Rect r, double neck, double t) {
    final w = r.width;
    final drop = Curves.easeOutBack.transform((t / 0.45).clamp(0.0, 1.0));
    final pop = ((t - 0.35) / 0.65).clamp(0.0, 1.0);

    final cork = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        r.left + neck + w * 0.06,
        r.top - w * 0.3,
        r.right - neck - w * 0.06,
        r.top + w * 0.16,
      ).translate(0, -w * 0.5 * (1 - drop)),
      Radius.circular(w * 0.1),
    );
    canvas.drawRRect(
      cork,
      Paint()..color = AppColors.cork.withValues(alpha: min(1, t * 6)),
    );
    if (pop <= 0) return;

    final c = Offset(r.center.dx, r.top - w * 0.62);
    if (pop < 1) {
      // Sparkles thrown out as the star appears.
      final spark = Paint()
        ..color = const Color(0xFFFFF59D).withValues(alpha: 1 - pop);
      for (var k = 0; k < 8; k++) {
        final a = k * pi / 4 + 0.3;
        canvas.drawCircle(
          c + Offset(cos(a), sin(a)) * (w * (0.3 + 0.55 * pop)),
          w * 0.04 * (1 - pop * 0.5),
          spark,
        );
      }
    }

    final star = Path();
    for (var i = 0; i < 10; i++) {
      final radius = w * (i.isEven ? 0.4 : 0.18);
      final a = -pi / 2 + i * pi / 5;
      final o = Offset(cos(a), sin(a)) * radius;
      i == 0 ? star.moveTo(o.dx, o.dy) : star.lineTo(o.dx, o.dy);
    }
    star.close();
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(Curves.elasticOut.transform(pop));
    canvas.rotate((1 - Curves.easeOut.transform(pop)) * -0.8);
    canvas.drawPath(
      star,
      Paint()
        ..color = const Color(0x66FFE082)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.12),
    );
    canvas.drawPath(
      star,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF176), Color(0xFFFFB300)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: w * 0.4)),
    );
    canvas.drawPath(
      star,
      Paint()
        ..color = const Color(0xFFF57F17)
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, w * 0.035)
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  /// Share of the tube height that a full load of liquid occupies.
  static const _fillFraction = 0.88;

  /// Merges neighbouring units of the same colour into (colour, units) runs.
  /// The lowest [hiddenCount] units count as [_unknown].
  List<(int, double)> _segments(List<int> tube, int hiddenCount) {
    final out = <(int, double)>[];
    for (var k = 0; k < tube.length; k++) {
      final c = k < hiddenCount ? _unknown : tube[k];
      if (out.isNotEmpty && out.last.$1 == c) {
        out.last = (c, out.last.$2 + 1);
      } else {
        out.add((c, 1.0));
      }
    }
    return out;
  }

  static final _labelCache = <String, TextPainter>{};

  void _drawLabel(Canvas canvas, String text, Offset center, double size) {
    final key = '$text-${size.round()}';
    final painter = _labelCache[key] ??= TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size.roundToDouble(),
          fontWeight: FontWeight.w900,
          color: Colors.white,
          shadows: const [Shadow(color: Colors.black87, blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  void _drawTube(
    Canvas canvas,
    Rect r,
    List<(int, double)> segs, {
    double sealed = 0,
    bool glow = false,
    double tilt = 0,
    double wave = 0,
    double wavePhase = 0,
  }) {
    final body = tubeStyle.body(r);
    final closed = Path.from(body)..close();
    final neck = r.width * tubeStyle.neck;

    if (glow) {
      canvas.drawPath(
        closed,
        Paint()
          ..color = AppColors.hintGlow
          ..style = PaintingStyle.stroke
          ..strokeWidth = r.width * 0.28
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r.width * 0.18),
      );
    }

    canvas.drawPath(closed, Paint()..color = const Color(0x22FFFFFF));

    canvas.save();
    canvas.clipPath(closed);
    final unit = r.height * _fillFraction / kTubeCapacity;
    final labelSize = min(unit * 0.62, r.width * 0.6);
    // In a tilted tube the liquid stays level with the ground, so every
    // layer leans towards the lip. The lean is limited so that layers keep
    // roughly their size.
    final slope = -tan(tilt.clamp(-0.75, 0.75));
    final cx = r.center.dx;
    // Points along a layer boundary that crosses the tube's axis at [y].
    List<Offset> boundary(double y, {double ripple = 0}) => [
      for (var k = 0; k <= 8; k++)
        Offset(
          r.left + r.width * k / 8,
          y +
              slope * (r.left + r.width * k / 8 - cx) +
              ripple * sin(wavePhase + k * 1.3),
        ),
    ];
    final live = [
      for (final seg in segs)
        if (seg.$2 > 0) seg,
    ];
    var y = r.bottom;
    var lower = [r.bottomLeft, r.bottomRight];
    for (var n = 0; n < live.length; n++) {
      final (c, amount) = live[n];
      final h = amount * unit;
      final isTop = n == live.length - 1;
      final upper = boundary(y - h, ripple: isTop ? wave : 0);
      final rect = Rect.fromLTRB(r.left, y - h, r.right, y + 0.5);
      final base = c == _unknown
          ? const Color(0xFF4B5070)
          : AppColors.liquids[c];
      canvas.drawPath(
        Path()..addPolygon([
          for (final o in lower) o.translate(0, 0.5),
          ...upper.reversed,
        ], true),
        Paint()
          ..shader = LinearGradient(
            colors: [
              Color.lerp(base, Colors.white, 0.18)!,
              base,
              Color.lerp(base, Colors.black, 0.22)!,
            ],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
      if (c == _unknown || colorBlind) {
        final text = c == _unknown ? '?' : _letters[c % _letters.length];
        for (var k = 0; k < (amount + 0.001).floor(); k++) {
          _drawLabel(
            canvas,
            text,
            Offset(r.center.dx, y - (k + 0.5) * unit),
            labelSize,
          );
        }
      }
      if (isTop) {
        // Highlight on the liquid surface.
        canvas.drawPath(
          Path()..addPolygon([
            ...upper,
            for (final o in upper.reversed) o.translate(0, r.width * 0.06),
          ], true),
          Paint()..color = const Color(0x55FFFFFF),
        );
      }
      lower = upper;
      y -= h;
    }
    // Glass reflection.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          r.left + r.width * 0.16 + neck,
          r.top + r.height * 0.08,
          r.width * 0.1,
          r.height * 0.7,
        ),
        Radius.circular(r.width * 0.05),
      ),
      Paint()..color = const Color(0x33FFFFFF),
    );
    canvas.restore();

    final stroke = Paint()
      ..color = const Color(0xE6FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2.0, r.width * 0.055)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(body, stroke);
    // Rim.
    canvas.drawLine(
      Offset(r.left + neck - r.width * 0.07, r.top),
      Offset(r.right - neck + r.width * 0.07, r.top),
      stroke..strokeWidth *= 1.5,
    );

    if (sealed > 0) _drawSeal(canvas, r, neck, sealed);
  }

  @override
  bool shouldRepaint(BoardPainter oldDelegate) => true;
}
