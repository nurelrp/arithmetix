// Karen — the violet owl in round glasses who teaches. Drawn in code (no image files),
// with moods, blinking and a gentle bob, so she can react to every answer.
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'theme.dart';

enum Mood { idle, wave, happy, sad, think, cheer }

class Karen extends StatefulWidget {
  final double size;
  final Mood mood;
  const Karen({super.key, this.size = 120, this.mood = Mood.idle});
  @override
  State<Karen> createState() => _KarenState();
}

class _KarenState extends State<Karen> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, _) => CustomPaint(size: Size(widget.size, widget.size * 1.12), painter: _OwlPainter(widget.mood, c.value)),
        ),
      );
}

class _OwlPainter extends CustomPainter {
  final Mood mood;
  final double t; // 0..1 loop
  _OwlPainter(this.mood, this.t);

  static const body = C.p, belly = Color(0xFFEFEAFF), dark = Color(0xFF4B30C8), beak = C.gold, frame = Color(0xFF1F1D2B);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 220;
    canvas.scale(s);
    final tau = t * 2 * math.pi;
    final double bounce = switch (mood) {
      Mood.cheer => -math.max(0.0, math.sin(tau * 4)) * 16,
      Mood.happy => -math.max(0.0, math.sin(tau * 2)) * 8,
      _ => math.sin(tau) * 3,
    };
    final p = Paint()..isAntiAlias = true;
    // shadow stays on the floor
    p.color = const Color(0x22000000);
    canvas.drawOval(Rect.fromCenter(center: const Offset(110, 238), width: 140 + bounce, height: 16), p);
    canvas.save();
    canvas.translate(0, bounce);
    // ear tufts
    p.color = dark;
    canvas.drawPath(Path()..moveTo(40, 40)..lineTo(58, 8)..lineTo(78, 34)..close(), p);
    canvas.drawPath(Path()..moveTo(180, 40)..lineTo(162, 8)..lineTo(142, 34)..close(), p);
    // body
    p.color = body;
    canvas.drawPath(
        Path()
          ..moveTo(110, 22)
          ..cubicTo(180, 22, 196, 80, 196, 140)
          ..cubicTo(196, 205, 160, 232, 110, 232)
          ..cubicTo(60, 232, 24, 205, 24, 140)
          ..cubicTo(24, 80, 40, 22, 110, 22)
          ..close(),
        p);
    // belly with feather marks
    p.color = belly;
    canvas.drawPath(
        Path()
          ..moveTo(110, 108)
          ..cubicTo(156, 108, 166, 150, 162, 184)
          ..cubicTo(158, 214, 136, 226, 110, 226)
          ..cubicTo(84, 226, 62, 214, 58, 184)
          ..cubicTo(54, 150, 64, 108, 110, 108)
          ..close(),
        p);
    final fe = Paint()
      ..color = dark.withValues(alpha: .35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var r = 0; r < 3; r++) {
      for (var k = 0; k < 3; k++) {
        final x = 86.0 + k * 24 - (r % 2) * 12, y = 148.0 + r * 22;
        canvas.drawPath(Path()..moveTo(x, y)..quadraticBezierTo(x + 8, y + 8, x + 16, y), fe);
      }
    }
    // wings
    p.color = dark;
    final wave = math.sin(tau * 3) * 12;
    switch (mood) {
      case Mood.wave:
        canvas.drawPath(Path()..moveTo(34, 120)..quadraticBezierTo(14, 160, 34, 206)..quadraticBezierTo(50, 170, 48, 124)..close(), p);
        canvas.drawPath(Path()..moveTo(186, 130)..quadraticBezierTo(232, 96 + wave, 226 + wave * .4, 48 + wave)..quadraticBezierTo(204, 70, 176, 104)..close(), p);
      case Mood.happy || Mood.cheer:
        canvas.drawPath(Path()..moveTo(36, 130)..quadraticBezierTo(-10, 96 - wave, -6 - wave * .3, 48 - wave)..quadraticBezierTo(16, 70, 46, 104)..close(), p);
        canvas.drawPath(Path()..moveTo(184, 130)..quadraticBezierTo(230, 96 + wave, 226 + wave * .3, 48 + wave)..quadraticBezierTo(204, 70, 174, 104)..close(), p);
      case Mood.think:
        canvas.drawPath(Path()..moveTo(34, 120)..quadraticBezierTo(14, 160, 34, 206)..quadraticBezierTo(50, 170, 48, 124)..close(), p);
        canvas.drawPath(Path()..moveTo(180, 150)..quadraticBezierTo(170, 120, 132, 138)..quadraticBezierTo(150, 160, 176, 170)..close(), p);
      default:
        final droop = mood == Mood.sad ? 10.0 : 0.0;
        canvas.drawPath(Path()..moveTo(34, 120 + droop)..quadraticBezierTo(14, 160 + droop, 34, 206 + droop)..quadraticBezierTo(50, 170 + droop, 48, 124 + droop)..close(), p);
        canvas.drawPath(Path()..moveTo(186, 120 + droop)..quadraticBezierTo(206, 160 + droop, 186, 206 + droop)..quadraticBezierTo(170, 170 + droop, 172, 124 + droop)..close(), p);
    }
    // glasses: tinted lenses, dark round frames and a bridge
    p.color = const Color(0x33FFFFFF);
    canvas.drawCircle(const Offset(78, 88), 31, p);
    canvas.drawCircle(const Offset(142, 88), 31, p);
    // eyes
    final blink = (t * 4) % 1 > .96 && mood != Mood.happy && mood != Mood.cheer;
    final ink = Paint()..color = C.ink;
    final white = Paint()..color = Colors.white;
    final st = Paint()
      ..color = C.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    if (mood == Mood.happy || mood == Mood.cheer) {
      for (final x in [78.0, 142.0]) {
        canvas.drawPath(Path()..moveTo(x - 13, 96)..quadraticBezierTo(x, 78, x + 13, 96), st);
      }
    } else if (blink) {
      for (final x in [78.0, 142.0]) {
        canvas.drawLine(Offset(x - 12, 90), Offset(x + 12, 90), st);
      }
    } else {
      final look = mood == Mood.think ? const Offset(4, -5) : mood == Mood.sad ? const Offset(0, 4) : Offset.zero;
      for (final x in [78.0, 142.0]) {
        canvas.drawCircle(Offset(x, 90), 16, white);
        canvas.drawCircle(Offset(x + 2, 92) + look, 9, ink);
        canvas.drawCircle(Offset(x + 5, 88) + look, 3, white);
      }
      if (mood == Mood.sad) {
        // eyelids half down
        p.color = body;
        for (final x in [78.0, 142.0]) {
          canvas.drawArc(Rect.fromCircle(center: Offset(x, 90), radius: 17), math.pi, math.pi, true, p);
        }
      }
    }
    final fr = Paint()
      ..color = frame
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    canvas.drawCircle(const Offset(78, 88), 31, fr);
    canvas.drawCircle(const Offset(142, 88), 31, fr);
    canvas.drawLine(const Offset(106, 84), const Offset(114, 84), fr);
    // beak
    p.color = beak;
    if (mood == Mood.cheer || mood == Mood.happy) {
      canvas.drawPath(Path()..moveTo(98, 116)..lineTo(122, 116)..lineTo(110, 128)..close(), p);
      canvas.drawPath(Path()..moveTo(101, 128)..lineTo(119, 128)..lineTo(110, 138)..close(), Paint()..color = C.goldD);
    } else {
      canvas.drawPath(Path()..moveTo(100, 116)..lineTo(120, 116)..lineTo(110, 136)..close(), p);
    }
    canvas.restore();
    // feet
    final ft = Paint()
      ..color = beak
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    for (final x in [88.0, 132.0]) {
      final y = 230 + bounce.clamp(-4.0, 0.0);
      canvas.drawLine(Offset(x - 8, y), Offset(x - 16, y + 10), ft);
      canvas.drawLine(Offset(x, y + 1), Offset(x, y + 12), ft);
      canvas.drawLine(Offset(x + 8, y), Offset(x + 16, y + 10), ft);
    }
  }

  @override
  bool shouldRepaint(_OwlPainter o) => o.t != t || o.mood != mood;
}

// Karen with a speech bubble beside her.
class KarenSays extends StatelessWidget {
  final String text;
  final Mood mood;
  final double size;
  const KarenSays(this.text, {super.key, this.mood = Mood.idle, this.size = 96});
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Karen(size: size, mood: mood),
        const SizedBox(width: 10),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line, width: 2.5)),
            child: Text(text, style: tx(16, w: FontWeight.w800, h: 1.3)),
          ),
        ),
      ]);
}
