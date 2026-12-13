// Look «Сумерки»: violet primary, gold rewards, white surfaces, chunky buttons with a bottom edge.
import 'package:material_ui/material_ui.dart';

class C {
  static const p = Color(0xFF6A4CF0); // violet
  static const pd = Color(0xFF4B30C8); // violet edge
  static const light = Color(0xFFEFEAFF);
  static const gold = Color(0xFFFFB020);
  static const goldD = Color(0xFFD98E00);
  static const green = Color(0xFF2BC46B);
  static const greenD = Color(0xFF1E9A52);
  static const greenL = Color(0xFFDDF7E8);
  static const red = Color(0xFFFF4B6E);
  static const redD = Color(0xFFD62F52);
  static const redL = Color(0xFFFFE1E7);
  static const flame = Color(0xFFFF7A1A);
  static const ink = Color(0xFF1F1D2B);
  static const mut = Color(0xFF77738A);
  static const line = Color(0xFFE5E2EC);
  static const lock = Color(0xFFE5E2EC);
  static const lockD = Color(0xFFCBC7D6);
  static const bg = Color(0xFFFFFFFF);
  static const wood = Color(0xFF8A5A33);
  static const woodL = Color(0xFFF6EFE4);
  static const beadOff = Color(0xFFE3DCCF);
}

TextStyle tx(double size, {FontWeight w = FontWeight.w800, Color color = C.ink, double? h, double? ls}) =>
    TextStyle(fontFamily: 'Nunito', fontSize: size, fontWeight: w, color: color, height: h, letterSpacing: ls);

// A button with a solid bottom edge that sinks when pressed.
class Chunky extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color, edge;
  final double radius, depth;
  final EdgeInsets padding;
  final Color? border;
  const Chunky({super.key, required this.child, this.onTap, this.color = C.p, this.edge = C.pd, this.radius = 18, this.depth = 5, this.padding = const EdgeInsets.symmetric(vertical: 16, horizontal: 20), this.border});
  @override
  State<Chunky> createState() => _ChunkyState();
}

class _ChunkyState extends State<Chunky> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final d = down ? 0.0 : widget.depth;
    return GestureDetector(
      onTapDown: on ? (_) => setState(() => down = true) : null,
      onTapUp: on ? (_) => setState(() => down = false) : null,
      onTapCancel: on ? () => setState(() => down = false) : null,
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        margin: EdgeInsets.only(top: widget.depth - d),
        padding: widget.padding,
        decoration: BoxDecoration(
          color: on ? widget.color : C.lock,
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.border != null ? Border.all(color: widget.border!, width: 2.5) : null,
          boxShadow: [BoxShadow(color: on ? widget.edge : C.lockD, offset: Offset(0, d))],
        ),
        child: DefaultTextStyle.merge(style: tx(18, w: FontWeight.w900, color: on ? Colors.white : C.mut, ls: .6), textAlign: TextAlign.center, child: Center(widthFactor: 1, heightFactor: 1, child: widget.child)),
      ),
    );
  }
}

class BigButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color color, edge;
  final Color? textColor;
  const BigButton(this.text, {super.key, this.onTap, this.color = C.p, this.edge = C.pd, this.textColor});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Chunky(onTap: onTap, color: color, edge: edge, child: Text(text.toUpperCase(), style: textColor != null ? TextStyle(color: textColor) : null)),
      );
}

// Small icon + number used in the top bar.
class Stat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  const Stat(this.icon, this.color, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: color, size: 24), const SizedBox(width: 5), Text(value, style: tx(18, w: FontWeight.w900, color: color))]);
}
