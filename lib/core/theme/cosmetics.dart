import 'dart:math';

import 'package:flutter/material.dart';

/// Something the player can buy with coins and then switch on.
abstract interface class Cosmetic {
  /// Stable key used in saved data.
  String get id;
  String get label;

  /// Coins to buy it; 0 means owned from the start.
  int get price;
}

/// Shape of the tubes on the board.
enum TubeStyle implements Cosmetic {
  classic('Classic', 0),
  jar('Jar', 60),
  flask('Flask', 120),
  vial('Vial', 100);

  const TubeStyle(this.label, this.price);

  @override
  final String label;
  @override
  final int price;

  @override
  String get id => 'tube_$name';

  /// How far the opening is narrower than the body on each side, as a
  /// fraction of the tube width.
  double get neck => switch (this) {
    flask => 0.2,
    vial => 0.16,
    _ => 0,
  };

  /// Open outline of the glass inside [r], from the top-left of the opening
  /// round the bottom to the top-right.
  Path body(Rect r) {
    final w = r.width;
    switch (this) {
      case TubeStyle.classic:
        final rad = w / 2;
        return Path()
          ..moveTo(r.left, r.top)
          ..lineTo(r.left, r.bottom - rad)
          ..arcToPoint(
            Offset(r.right, r.bottom - rad),
            radius: Radius.circular(rad),
            clockwise: false,
          )
          ..lineTo(r.right, r.top);
      case TubeStyle.jar:
        final c = w * 0.24;
        return Path()
          ..moveTo(r.left, r.top)
          ..lineTo(r.left, r.bottom - c)
          ..arcToPoint(
            Offset(r.left + c, r.bottom),
            radius: Radius.circular(c),
            clockwise: false,
          )
          ..lineTo(r.right - c, r.bottom)
          ..arcToPoint(
            Offset(r.right, r.bottom - c),
            radius: Radius.circular(c),
            clockwise: false,
          )
          ..lineTo(r.right, r.top);
      case TubeStyle.flask:
        final n = w * neck;
        final y1 = r.top + r.height * 0.14;
        final y2 = r.top + r.height * 0.28;
        final mid = (y1 + y2) / 2;
        final rad = w / 2;
        return Path()
          ..moveTo(r.left + n, r.top)
          ..lineTo(r.left + n, y1)
          ..cubicTo(r.left + n, mid, r.left, mid, r.left, y2)
          ..lineTo(r.left, r.bottom - rad)
          ..arcToPoint(
            Offset(r.right, r.bottom - rad),
            radius: Radius.circular(rad),
            clockwise: false,
          )
          ..lineTo(r.right, y2)
          ..cubicTo(r.right, mid, r.right - n, mid, r.right - n, y1)
          ..lineTo(r.right - n, r.top);
      case TubeStyle.vial:
        // Medicine vial: short neck, square shoulders, flat base.
        final n = w * neck;
        final y1 = r.top + r.height * 0.09;
        final y2 = r.top + r.height * 0.15;
        final c = w * 0.16;
        return Path()
          ..moveTo(r.left + n, r.top)
          ..lineTo(r.left + n, y1)
          ..quadraticBezierTo(r.left, y1, r.left, y2)
          ..lineTo(r.left, r.bottom - c)
          ..arcToPoint(
            Offset(r.left + c, r.bottom),
            radius: Radius.circular(c),
            clockwise: false,
          )
          ..lineTo(r.right - c, r.bottom)
          ..arcToPoint(
            Offset(r.right, r.bottom - c),
            radius: Radius.circular(c),
            clockwise: false,
          )
          ..lineTo(r.right, y2)
          ..quadraticBezierTo(r.right, y1, r.right - n, y1)
          ..lineTo(r.right - n, r.top);
    }
  }
}

/// What falls when a level is won.
enum ConfettiStyle implements Cosmetic {
  classic('Confetti', 0),
  stars('Stars', 50),
  bubbles('Bubbles', 50),
  hearts('Hearts', 70),
  firstAid('First aid', 70);

  const ConfettiStyle(this.label, this.price);

  @override
  final String label;
  @override
  final int price;

  @override
  String get id => 'confetti_$name';

  /// One piece of this style, centred on the origin and [size] across.
  Path piece(double size) {
    final r = size / 2;
    switch (this) {
      case ConfettiStyle.classic:
        return Path()..addRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: size,
            height: size * 0.55,
          ),
        );
      case ConfettiStyle.bubbles:
        return Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
      case ConfettiStyle.stars:
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final radius = i.isEven ? r * 1.3 : r * 0.55;
          final a = -pi / 2 + i * pi / 5;
          final p = Offset(cos(a) * radius, sin(a) * radius);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        return path..close();
      case ConfettiStyle.hearts:
        final s = r * 1.3;
        return Path()
          ..moveTo(0, s * 0.9)
          ..cubicTo(-s * 1.6, -s * 0.2, -s * 0.6, -s * 1.2, 0, -s * 0.4)
          ..cubicTo(s * 0.6, -s * 1.2, s * 1.6, -s * 0.2, 0, s * 0.9)
          ..close();
      case ConfettiStyle.firstAid:
        return medicalCross(Offset.zero, r * 1.2);
    }
  }
}

/// The part of the year a seasonal item is on sale, as month and day.
class Season {
  const Season(this.fromMonth, this.fromDay, this.toMonth, this.toDay);

  final int fromMonth, fromDay, toMonth, toDay;

  /// Whether [date] falls inside the season, which may run over New Year.
  bool includes(DateTime date) {
    final d = date.month * 100 + date.day;
    final from = fromMonth * 100 + fromDay;
    final to = toMonth * 100 + toDay;
    return from <= to ? d >= from && d <= to : d >= from || d <= to;
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Last day on sale, e.g. "20 Nov".
  String get ends => '$toDay ${_months[toMonth - 1]}';
}

/// Backdrop behind every screen.
enum BackgroundTheme implements Cosmetic {
  clinic('Clinic', 0, [
    Color(0xFF0C3B4A),
    Color(0xFF14707A),
    Color(0xFF082A38),
  ]),
  lab('Lab', 40, [Color(0xFF14274A), Color(0xFF2A5C8A), Color(0xFF0C1830)]),
  pharmacy('Pharmacy', 80, [
    Color(0xFF3A1E5C),
    Color(0xFF6B3FA0),
    Color(0xFF22123A),
  ]),
  theatre('Theatre', 100, [
    Color(0xFF0E3B2E),
    Color(0xFF1F7A5C),
    Color(0xFF082A20),
  ]),
  // Seasonal: on sale only for part of the year, kept for good once bought.
  lights('Festival', 60, [
    Color(0xFF3B0F2E),
    Color(0xFF9C4A12),
    Color(0xFF2A0E3A),
  ], season: Season(10, 10, 11, 20)),
  winter('Winter', 60, [
    Color(0xFF0E2A4D),
    Color(0xFF4F7FA8),
    Color(0xFF0A1B33),
  ], season: Season(12, 10, 1, 10)),
  spring('Spring', 60, [
    Color(0xFF5A1E6B),
    Color(0xFF1E8A6B),
    Color(0xFF8A3A1E),
  ], season: Season(3, 1, 3, 31)),
  summer('Summer', 60, [
    Color(0xFF0E5A7A),
    Color(0xFFC77A1E),
    Color(0xFF0B3550),
  ], season: Season(5, 15, 6, 30));

  const BackgroundTheme(this.label, this.price, this.colors, {this.season});

  /// When this theme can be bought; null means always.
  final Season? season;

  @override
  final String label;
  @override
  final int price;
  final List<Color> colors;

  @override
  String get id => 'bg_$name';

  /// Artwork drawn over the gradient.
  CustomPainter get pattern => _ThemePattern(this);

  BoxDecoration get decoration => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
    ),
  );
}

/// A plus sign centred on [c] whose arms reach [r] from the centre.
Path medicalCross(Offset c, double r) {
  final t = r * 0.36;
  return Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: r * 2, height: t * 2),
        Radius.circular(t * 0.3),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: t * 2, height: r * 2),
        Radius.circular(t * 0.3),
      ),
    );
}

/// Faint artwork for a background: a grid of small shapes and, for some
/// themes, one larger feature.
class _ThemePattern extends CustomPainter {
  const _ThemePattern(this.theme);

  final BackgroundTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 5;
    final fill = Paint()..color = const Color(0x14FFFFFF);
    final stroke = Paint()
      ..color = const Color(0x24FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (step * 0.025).clamp(0.8, 2.5)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (theme == BackgroundTheme.theatre) {
      _theatre(canvas, size, step, stroke);
      return;
    }

    var row = 0;
    for (var y = step * 0.5; y < size.height; y += step, row++) {
      for (var x = row.isEven ? step * 0.5 : step; x < size.width; x += step) {
        _motif(canvas, Offset(x, y), step, fill, stroke);
      }
    }
    if (theme == BackgroundTheme.clinic) _heartbeat(canvas, size, step, stroke);
    if (theme == BackgroundTheme.lab) _bubbles(canvas, size, step, stroke);
  }

  void _motif(Canvas canvas, Offset c, double step, Paint fill, Paint stroke) {
    switch (theme) {
      case BackgroundTheme.clinic:
        canvas.drawPath(medicalCross(c, step * 0.11), fill);
      case BackgroundTheme.lab:
        // Hexagon, as in a drawing of a molecule.
        final path = Path();
        for (var i = 0; i < 6; i++) {
          final a = pi / 6 + i * pi / 3;
          final p = c + Offset(cos(a), sin(a)) * (step * 0.15);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path..close(), stroke);
      case BackgroundTheme.pharmacy:
        // Capsule, tilted, with one half filled.
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(-pi / 4);
        final pill = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: step * 0.34,
            height: step * 0.14,
          ),
          Radius.circular(step * 0.07),
        );
        canvas.drawRRect(pill, stroke);
        canvas.clipRect(Rect.fromLTRB(0, -step, step, step));
        canvas.drawRRect(pill, fill);
        canvas.restore();
      case BackgroundTheme.lights:
        canvas.drawCircle(c, step * 0.12, fill);
        canvas.drawCircle(c, step * 0.045, fill);
      case BackgroundTheme.winter:
        for (var i = 0; i < 3; i++) {
          final d = Offset(cos(i * pi / 3), sin(i * pi / 3)) * (step * 0.12);
          canvas.drawLine(c - d, c + d, stroke);
        }
      case BackgroundTheme.spring:
        for (var i = 0; i < 5; i++) {
          final a = -pi / 2 + i * 2 * pi / 5;
          canvas.drawCircle(
            c + Offset(cos(a), sin(a)) * (step * 0.075),
            step * 0.05,
            fill,
          );
        }
      case BackgroundTheme.summer:
        canvas.drawCircle(c, step * 0.06, fill);
        for (var i = 0; i < 8; i++) {
          final d = Offset(cos(i * pi / 4), sin(i * pi / 4));
          canvas.drawLine(c + d * (step * 0.09), c + d * (step * 0.14), stroke);
        }
      case BackgroundTheme.theatre:
        break;
    }
  }

  /// One heartbeat trace near the bottom.
  void _heartbeat(Canvas canvas, Size size, double step, Paint stroke) {
    final y0 = size.height * 0.84;
    final line = Path()..moveTo(0, y0);
    for (var x = 0.0; x < size.width; x += step * 2.5) {
      line
        ..lineTo(x + step * 1.0, y0)
        ..lineTo(x + step * 1.2, y0 - step * 0.18)
        ..lineTo(x + step * 1.4, y0 + step * 0.12)
        ..lineTo(x + step * 1.6, y0 - step * 0.7)
        ..lineTo(x + step * 1.8, y0 + step * 0.4)
        ..lineTo(x + step * 2.0, y0)
        ..lineTo(x + step * 2.5, y0);
    }
    canvas.drawPath(line, stroke);
  }

  /// Bubbles rising up one side.
  void _bubbles(Canvas canvas, Size size, double step, Paint stroke) {
    const bubbles = [
      (0.86, 0.92, 0.22),
      (0.74, 0.84, 0.12),
      (0.9, 0.76, 0.16),
      (0.8, 0.68, 0.08),
      (0.88, 0.6, 0.11),
      (0.82, 0.53, 0.06),
    ];
    for (final (x, y, r) in bubbles) {
      canvas.drawCircle(
        Offset(size.width * x, size.height * y),
        step * r,
        stroke,
      );
    }
  }

  /// Operating theatre: wall tiles and a surgical lamp shining down.
  void _theatre(Canvas canvas, Size size, double step, Paint stroke) {
    final tile = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = stroke.strokeWidth;
    for (var x = step / 2; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), tile);
    }
    for (var y = step / 2; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), tile);
    }

    final lamp = Offset(size.width / 2, size.height * 0.1);
    final r = step * 0.8;
    final beam = Rect.fromLTRB(0, lamp.dy, size.width, size.height * 0.75);
    canvas.drawPath(
      Path()
        ..moveTo(lamp.dx - r, lamp.dy)
        ..lineTo(lamp.dx + r, lamp.dy)
        ..lineTo(lamp.dx + r * 2.6, beam.bottom)
        ..lineTo(lamp.dx - r * 2.6, beam.bottom)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x26FFFFFF), Color(0x00FFFFFF)],
        ).createShader(beam),
    );
    final head = Rect.fromCenter(center: lamp, width: r * 2, height: r * 0.7);
    canvas.drawOval(head, Paint()..color = const Color(0x2EFFFFFF));
    canvas.drawOval(head, stroke);
    for (final dx in [-0.55, 0.0, 0.55]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: lamp + Offset(r * dx, 0),
          width: r * 0.36,
          height: r * 0.26,
        ),
        Paint()..color = const Color(0x40FFFFFF),
      );
    }
    canvas.drawLine(lamp - Offset(0, r * 0.35), Offset(lamp.dx, 0), stroke);
  }

  @override
  bool shouldRepaint(_ThemePattern old) => old.theme != theme;
}
