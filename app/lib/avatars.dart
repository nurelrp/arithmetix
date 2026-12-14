// Karen's friends: ten animal avatars a player can choose. Drawn in code in Karen's style (big round eyes with a
// light spot, soft shapes, bright colours), each on its own coloured circle.
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'i18n.dart';
import 'theme.dart';

const avatarCount = 10;

// names in Russian; shown through tr()
const avatarNames = ['Совёнок', 'Лиса', 'Кот', 'Панда', 'Медведь', 'Зайка', 'Пингвин', 'Лягушка', 'Ёжик', 'Лев'];
const _bg = [Color(0xFFD8F5F0), Color(0xFFFFE6D6), Color(0xFFE3E9F4), Color(0xFFE2F4DC), Color(0xFFF4E6DA), Color(0xFFFFE1EC), Color(0xFFDCEEFF), Color(0xFFE2F7D6), Color(0xFFFFF0D2), Color(0xFFFFF1CC)];

String avatarName(int i) => tr(avatarNames[i.clamp(0, avatarCount - 1)]);

// Accessories from the shop, worn over any avatar. Names in Russian (shown through tr()), prices in gems.
const accNames = ['Звёздочки', 'Шарф', 'Медаль', 'Золотая рамка', 'Шапка выпускника', 'Корона'];
const accPrices = [30, 50, 60, 80, 120, 150];
int get accCount => accNames.length;

class AvatarPic extends StatelessWidget {
  final int id;
  final double size;
  final bool ring; // violet ring when selected
  final int acc; // accessory from the shop, -1 none
  const AvatarPic(this.id, {super.key, this.size = 56, this.ring = false, this.acc = -1});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: ring ? Border.all(color: C.p, width: size * .06) : null),
        child: ClipOval(child: CustomPaint(painter: _AvatarPainter(id.clamp(0, avatarCount - 1)), foregroundPainter: acc >= 0 && acc < accNames.length ? _AccPainter(acc) : null)),
      );
}

class _AvatarPainter extends CustomPainter {
  final int id;
  _AvatarPainter(this.id);

  static const ink = Color(0xFF1F1D2B);

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100);
    final p = Paint()..isAntiAlias = true;
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 100), p..color = _bg[id]);
    switch (id) {
      case 0:
        _owlet(c, p);
      case 1:
        _fox(c, p);
      case 2:
        _cat(c, p);
      case 3:
        _panda(c, p);
      case 4:
        _bear(c, p);
      case 5:
        _bunny(c, p);
      case 6:
        _penguin(c, p);
      case 7:
        _frog(c, p);
      case 8:
        _hedgehog(c, p);
      default:
        _lion(c, p);
    }
  }

  // Karen's eye: white, dark pupil, a light spot
  void _eye(Canvas c, double x, double y, double r, {Color white = Colors.white}) {
    c.drawCircle(Offset(x, y), r, Paint()..color = white);
    c.drawCircle(Offset(x + r * .12, y + r * .12), r * .56, Paint()..color = ink);
    c.drawCircle(Offset(x + r * .32, y - r * .14), r * .2, Paint()..color = Colors.white);
  }

  void _glasses(Canvas c, double x1, double x2, double y, double r) {
    final s = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    c.drawCircle(Offset(x1, y), r, s);
    c.drawCircle(Offset(x2, y), r, s);
    c.drawLine(Offset(x1 + r, y - 1), Offset(x2 - r, y - 1), s);
  }

  void _smile(Canvas c, double x, double y, double w, {Color color = ink, double sw = 2.6}) {
    c.drawPath(
        Path()
          ..moveTo(x - w, y)
          ..quadraticBezierTo(x, y + w * .9, x + w, y),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw
          ..strokeCap = StrokeCap.round);
  }

  void _cheeks(Canvas c, double y, double dx, {Color color = const Color(0x55FF6B8A)}) {
    c.drawOval(Rect.fromCenter(center: Offset(50 - dx, y), width: 10, height: 6), Paint()..color = color);
    c.drawOval(Rect.fromCenter(center: Offset(50 + dx, y), width: 10, height: 6), Paint()..color = color);
  }

  void _owlet(Canvas c, Paint p) {
    const body = Color(0xFF17A99A), dark = Color(0xFF0E7F74);
    c.drawPath(Path()..moveTo(22, 36)..lineTo(28, 14)..lineTo(40, 28)..close(), p..color = dark);
    c.drawPath(Path()..moveTo(78, 36)..lineTo(72, 14)..lineTo(60, 28)..close(), p);
    c.drawOval(const Rect.fromLTWH(16, 20, 68, 76), p..color = body);
    c.drawOval(const Rect.fromLTWH(30, 58, 40, 40), p..color = const Color(0xFFE6FAF7));
    _eye(c, 37, 46, 11);
    _eye(c, 63, 46, 11);
    c.drawPath(Path()..moveTo(45, 58)..lineTo(55, 58)..lineTo(50, 66)..close(), p..color = C.gold);
  }

  void _fox(Canvas c, Paint p) {
    const o = Color(0xFFFF7F32), od = Color(0xFFE0621A);
    c.drawPath(Path()..moveTo(16, 44)..lineTo(20, 8)..lineTo(44, 28)..close(), p..color = o);
    c.drawPath(Path()..moveTo(84, 44)..lineTo(80, 8)..lineTo(56, 28)..close(), p);
    c.drawPath(Path()..moveTo(22, 34)..lineTo(23, 16)..lineTo(36, 28)..close(), p..color = const Color(0xFF5A2E1A));
    c.drawPath(Path()..moveTo(78, 34)..lineTo(77, 16)..lineTo(64, 28)..close(), p);
    c.drawPath(
        Path()
          ..moveTo(14, 44)
          ..quadraticBezierTo(16, 22, 50, 22)
          ..quadraticBezierTo(84, 22, 86, 44)
          ..quadraticBezierTo(84, 74, 50, 92)
          ..quadraticBezierTo(16, 74, 14, 44)
          ..close(),
        p..color = o);
    c.drawPath(
        Path()
          ..moveTo(18, 56)
          ..quadraticBezierTo(36, 54, 50, 66)
          ..quadraticBezierTo(64, 54, 82, 56)
          ..quadraticBezierTo(74, 80, 50, 92)
          ..quadraticBezierTo(26, 80, 18, 56)
          ..close(),
        p..color = const Color(0xFFFFF4EA));
    _eye(c, 36, 48, 8.5);
    _eye(c, 64, 48, 8.5);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 72), width: 12, height: 9), p..color = ink);
    c.drawPath(Path()..moveTo(30, 40)..lineTo(42, 42), Paint()..color = od..strokeWidth = 2.5..strokeCap = StrokeCap.round);
  }

  void _cat(Canvas c, Paint p) {
    const g = Color(0xFF8A97B4);
    c.drawPath(Path()..moveTo(16, 50)..lineTo(22, 12)..lineTo(46, 32)..close(), p..color = g);
    c.drawPath(Path()..moveTo(84, 50)..lineTo(78, 12)..lineTo(54, 32)..close(), p);
    c.drawPath(Path()..moveTo(23, 36)..lineTo(25, 20)..lineTo(38, 31)..close(), p..color = const Color(0xFFFFB3C6));
    c.drawPath(Path()..moveTo(77, 36)..lineTo(75, 20)..lineTo(62, 31)..close(), p);
    c.drawOval(const Rect.fromLTWH(12, 26, 76, 66), p..color = g);
    _eye(c, 36, 54, 9);
    _eye(c, 64, 54, 9);
    _glasses(c, 36, 64, 54, 12.5);
    c.drawPath(Path()..moveTo(46, 69)..lineTo(54, 69)..lineTo(50, 74)..close(), p..color = const Color(0xFFFF7FA0));
    _smile(c, 45, 76, 4.5, sw: 2.2);
    _smile(c, 55, 76, 4.5, sw: 2.2);
    final w = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (final s in [-1.0, 1.0]) {
      c.drawLine(Offset(50 + s * 14, 72), Offset(50 + s * 30, 69), w);
      c.drawLine(Offset(50 + s * 14, 76), Offset(50 + s * 30, 78), w);
    }
  }

  void _panda(Canvas c, Paint p) {
    c.drawCircle(const Offset(24, 28), 12, p..color = ink);
    c.drawCircle(const Offset(76, 28), 12, p);
    c.drawOval(const Rect.fromLTWH(12, 22, 76, 70), p..color = Colors.white);
    for (final s in [-1.0, 1.0]) {
      c.save();
      c.translate(50 + s * 15, 54);
      c.rotate(s * -.5);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: 20, height: 26), p..color = ink);
      c.restore();
    }
    _eye(c, 35, 53, 6.5);
    _eye(c, 65, 53, 6.5);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 69), width: 12, height: 8), p..color = ink);
    _smile(c, 50, 75, 6);
    _cheeks(c, 72, 25);
    // a bamboo leaf behind the ear
    c.drawOval(Rect.fromCenter(center: const Offset(86, 14), width: 22, height: 8), p..color = C.green);
  }

  void _bear(Canvas c, Paint p) {
    const b = Color(0xFFA0663A);
    c.drawCircle(const Offset(24, 28), 13, p..color = b);
    c.drawCircle(const Offset(76, 28), 13, p);
    c.drawCircle(const Offset(24, 28), 7, p..color = const Color(0xFFE7B98E));
    c.drawCircle(const Offset(76, 28), 7, p);
    c.drawOval(const Rect.fromLTWH(12, 22, 76, 72), p..color = b);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 72), width: 36, height: 28), p..color = const Color(0xFFF1D2B0));
    _eye(c, 35, 51, 8);
    _eye(c, 65, 51, 8);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 66), width: 14, height: 10), p..color = ink);
    _smile(c, 50, 74, 6);
    // a little red bow tie
    c.drawPath(Path()..moveTo(50, 95)..lineTo(38, 89)..lineTo(38, 100)..close(), p..color = C.red);
    c.drawPath(Path()..moveTo(50, 95)..lineTo(62, 89)..lineTo(62, 100)..close(), p);
  }

  void _bunny(Canvas c, Paint p) {
    const w = Color(0xFFFFFFFF), pink = Color(0xFFFFB3C6);
    for (final s in [-1.0, 1.0]) {
      c.save();
      c.translate(50 + s * 14, 26);
      c.rotate(s * .18);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, -6), width: 16, height: 46), const Radius.circular(9)), p..color = w);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, -4), width: 8, height: 34), const Radius.circular(5)), p..color = pink);
      c.restore();
    }
    c.drawOval(const Rect.fromLTWH(16, 34, 68, 62), p..color = w);
    _eye(c, 37, 58, 8);
    _eye(c, 63, 58, 8);
    c.drawPath(Path()..moveTo(46, 70)..lineTo(54, 70)..lineTo(50, 75)..close(), p..color = const Color(0xFFFF7FA0));
    _smile(c, 46, 77, 4, sw: 2.2);
    _smile(c, 54, 77, 4, sw: 2.2);
    _cheeks(c, 72, 22);
  }

  void _penguin(Canvas c, Paint p) {
    const n = Color(0xFF26324A);
    c.drawOval(const Rect.fromLTWH(12, 18, 76, 82), p..color = n);
    c.drawPath(
        Path()
          ..moveTo(50, 42)
          ..quadraticBezierTo(30, 30, 24, 50)
          ..quadraticBezierTo(20, 80, 50, 92)
          ..quadraticBezierTo(80, 80, 76, 50)
          ..quadraticBezierTo(70, 30, 50, 42)
          ..close(),
        p..color = Colors.white);
    _eye(c, 38, 54, 7.5);
    _eye(c, 62, 54, 7.5);
    c.drawPath(Path()..moveTo(42, 64)..quadraticBezierTo(50, 60, 58, 64)..lineTo(50, 73)..close(), p..color = const Color(0xFFFF9F1C));
    _cheeks(c, 68, 20);
    // a knitted hat with a pompom
    c.drawPath(Path()..moveTo(18, 34)..quadraticBezierTo(50, -2, 82, 34)..close(), p..color = C.red);
    c.drawRect(const Rect.fromLTWH(18, 30, 64, 7), p..color = const Color(0xFFFFD6DF));
    c.drawCircle(const Offset(50, 9), 7, p..color = Colors.white);
  }

  void _frog(Canvas c, Paint p) {
    const g = Color(0xFF52C24A), gd = Color(0xFF3A9E33);
    c.drawCircle(const Offset(32, 34), 15, p..color = g);
    c.drawCircle(const Offset(68, 34), 15, p);
    c.drawOval(const Rect.fromLTWH(10, 34, 80, 60), p..color = g);
    _eye(c, 32, 33, 10);
    _eye(c, 68, 33, 10);
    _smile(c, 50, 66, 20, color: gd, sw: 3.2);
    _cheeks(c, 66, 30);
    c.drawCircle(const Offset(44, 56), 1.6, p..color = gd);
    c.drawCircle(const Offset(56, 56), 1.6, p);
    // a little crown
    c.drawPath(Path()..moveTo(40, 20)..lineTo(42, 8)..lineTo(47, 14)..lineTo(50, 5)..lineTo(53, 14)..lineTo(58, 8)..lineTo(60, 20)..close(), p..color = C.gold);
  }

  void _hedgehog(Canvas c, Paint p) {
    const sp = Color(0xFF8B5A3C);
    final spikes = Path();
    const n = 16;
    for (var i = 0; i <= n; i++) {
      final a = math.pi + i * math.pi / n;
      final r = i.isEven ? 46.0 : 36.0;
      final pt = Offset(50 + math.cos(a) * r, 62 + math.sin(a) * r * .95);
      i == 0 ? spikes.moveTo(pt.dx, pt.dy) : spikes.lineTo(pt.dx, pt.dy);
    }
    spikes.close();
    c.drawPath(spikes, p..color = sp);
    c.drawOval(const Rect.fromLTWH(14, 40, 72, 58), p..color = sp);
    c.drawOval(const Rect.fromLTWH(24, 44, 52, 52), p..color = const Color(0xFFF6D7AE));
    _eye(c, 39, 62, 7.5);
    _eye(c, 61, 62, 7.5);
    _glasses(c, 39, 61, 62, 10.5);
    c.drawCircle(const Offset(50, 76), 4.5, p..color = ink);
    _smile(c, 50, 82, 5);
    _cheeks(c, 78, 19);
  }

  void _lion(Canvas c, Paint p) {
    const mane = Color(0xFFE8892A), face = Color(0xFFFFC659);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      c.drawCircle(Offset(50 + math.cos(a) * 30, 56 + math.sin(a) * 30), 14, p..color = mane);
    }
    c.drawCircle(const Offset(50, 56), 32, p..color = mane);
    c.drawCircle(const Offset(30, 32), 7, p..color = face);
    c.drawCircle(const Offset(70, 32), 7, p);
    c.drawCircle(const Offset(50, 58), 25, p);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 70), width: 24, height: 16), p..color = const Color(0xFFFFE7B0));
    _eye(c, 41, 53, 6);
    _eye(c, 59, 53, 6);
    c.drawPath(Path()..moveTo(45, 64)..lineTo(55, 64)..lineTo(50, 69)..close(), p..color = const Color(0xFF7A3E1D));
    _smile(c, 46, 72, 4, sw: 2.2);
    _smile(c, 54, 72, 4, sw: 2.2);
  }

  @override
  bool shouldRepaint(_AvatarPainter o) => o.id != id;
}

class _AccPainter extends CustomPainter {
  final int acc;
  _AccPainter(this.acc);

  void _star(Canvas c, double x, double y, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5, rr = i.isEven ? r : r * .45;
      final pt = Offset(x + math.cos(a) * rr, y + math.sin(a) * rr);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(path..close(), p);
  }

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100);
    final p = Paint()..isAntiAlias = true;
    const ink = Color(0xFF1F1D2B);
    switch (acc) {
      case 0: // stars around the head
        p.color = C.gold;
        _star(c, 14, 18, 7, p);
        _star(c, 87, 24, 5.5, p);
        _star(c, 12, 74, 4.5, p);
      case 1: // a red scarf
        c.drawPath(
            Path()
              ..moveTo(16, 84)
              ..quadraticBezierTo(50, 96, 84, 84)
              ..lineTo(84, 94)
              ..quadraticBezierTo(50, 106, 16, 94)
              ..close(),
            p..color = C.red);
        c.drawRect(const Rect.fromLTWH(62, 90, 10, 12), p..color = const Color(0xFFD93A3A));
      case 2: // a gold medal on a ribbon
        c.drawPath(Path()..moveTo(40, 78)..lineTo(50, 90)..lineTo(60, 78)..lineTo(55, 78)..lineTo(50, 84)..lineTo(45, 78)..close(), p..color = const Color(0xFF3AA0FF));
        c.drawCircle(const Offset(50, 93), 8, p..color = C.gold);
        c.drawCircle(const Offset(50, 93), 4.5, p..color = const Color(0xFFFFE08A));
      case 3: // a gold frame
        c.drawCircle(const Offset(50, 50), 47, p
          ..color = C.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6);
      case 4: // a graduation cap
        c.drawRect(const Rect.fromLTWH(36, 10, 28, 10), p..color = ink);
        c.drawPath(Path()..moveTo(20, 10)..lineTo(50, 0)..lineTo(80, 10)..lineTo(50, 20)..close(), p..color = const Color(0xFF2E2B40));
        c.drawLine(const Offset(50, 10), const Offset(72, 14), Paint()..color = C.gold..strokeWidth = 2);
        c.drawLine(const Offset(72, 14), const Offset(72, 26), Paint()..color = C.gold..strokeWidth = 2);
        c.drawCircle(const Offset(72, 27), 2.6, p..color = C.gold);
      default: // a crown
        c.drawPath(Path()..moveTo(34, 20)..lineTo(32, 4)..lineTo(41, 12)..lineTo(50, 2)..lineTo(59, 12)..lineTo(68, 4)..lineTo(66, 20)..close(), p..color = C.gold);
        c.drawCircle(const Offset(50, 14), 2.6, p..color = C.red);
        c.drawCircle(const Offset(40, 16), 2, p..color = const Color(0xFF3AA0FF));
        c.drawCircle(const Offset(60, 16), 2, p);
    }
  }

  @override
  bool shouldRepaint(_AccPainter o) => o.acc != acc;
}

// A grid of the ten friends; tapping one selects it.
class AvatarGrid extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onPick;
  final double size;
  const AvatarGrid({super.key, required this.selected, required this.onPick, this.size = 58});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 10, runSpacing: 12, alignment: WrapAlignment.center, children: [
        for (var i = 0; i < avatarCount; i++)
          GestureDetector(
            onTap: () => onPick(i),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedScale(scale: selected == i ? 1.08 : 1, duration: const Duration(milliseconds: 150), child: AvatarPic(i, size: size, ring: selected == i)),
              const SizedBox(height: 4),
              SizedBox(width: size + 8, child: Text(avatarName(i), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: tx(12, w: FontWeight.w800, color: selected == i ? C.p : C.mut))),
            ]),
          ),
      ]);
}
