// Soroban: every rod has one upper bead worth 5 and four lower beads worth 1 each.
// A bead counts when it touches the bar. Tap a bead to move it (and the beads in its way).
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'theme.dart';

int abacusValue(List<int> d) => d.fold(0, (a, x) => a * 10 + x);
List<int> digitsOf(int v, int rods) => [for (var i = rods - 1; i >= 0; i--) (v ~/ _pow10(i)) % 10];
int _pow10(int i) => i == 0 ? 1 : 10 * _pow10(i - 1);

class Abacus extends StatefulWidget {
  final int rods;
  final int value;
  final bool readOnly;
  final bool showDigits;
  final ValueChanged<int>? onChanged;
  const Abacus({super.key, required this.rods, this.value = 0, this.readOnly = false, this.showDigits = false, this.onChanged});
  @override
  State<Abacus> createState() => AbacusState();
}

class AbacusState extends State<Abacus> {
  late List<int> d = digitsOf(widget.value, widget.rods);

  @override
  void didUpdateWidget(Abacus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.readOnly && (oldWidget.value != widget.value || oldWidget.rods != widget.rods)) d = digitsOf(widget.value, widget.rods);
  }

  void reset() => setState(() => d = List.filled(widget.rods, 0));

  void _set(int rod, int digit) {
    if (widget.readOnly || d[rod] == digit) return;
    HapticFeedback.selectionClick();
    setState(() => d[rod] = digit);
    widget.onChanged?.call(abacusValue(d));
  }

  static const gap = 66.0, pad = 26.0, h = 262.0, beadW = 56.0, beadH = 27.0, bar = 84.0;

  @override
  Widget build(BuildContext context) {
    final w = pad * 2 + gap * widget.rods;
    final beads = <Widget>[];
    for (var r = 0; r < widget.rods; r++) {
      final x = pad + gap * r + gap / 2;
      final v = d[r];
      final up = v >= 5, low = v % 5;
      // upper bead
      beads.add(_bead('u$r', x, up ? bar - beadH / 2 - 2 : 38, C.p, () => _set(r, up ? v - 5 : v + 5)));
      for (var j = 0; j < 4; j++) {
        final on = j < low;
        final y = on ? bar + 12 + beadH / 2 + j * beadH : h - 22 - beadH / 2 - (3 - j) * beadH;
        beads.add(_bead('l$r-$j', x, y, on ? C.gold : C.beadOff, () => _set(r, (up ? 5 : 0) + (on ? j : j + 1))));
      }
    }
    return FittedBox(
      child: SizedBox(
        width: w,
        height: h + (widget.showDigits ? 44 : 0),
        child: Stack(children: [
          Positioned(left: 0, top: 0, width: w, height: h, child: Container(decoration: BoxDecoration(color: C.wood, borderRadius: BorderRadius.circular(20)))),
          Positioned(left: 14, top: 14, width: w - 28, height: h - 28, child: Container(decoration: BoxDecoration(color: C.woodL, borderRadius: BorderRadius.circular(10)))),
          for (var r = 0; r < widget.rods; r++) Positioned(left: pad + gap * r + gap / 2 - 3, top: 14, width: 6, height: h - 28, child: const ColoredBox(color: Color(0xFFB9A58A))),
          Positioned(left: 14, top: bar, width: w - 28, height: 12, child: const ColoredBox(color: C.wood)),
          // unit marks on the bar: every third rod from the right
          for (var r = 0; r < widget.rods; r++)
            if ((widget.rods - 1 - r) % 3 == 0) Positioned(left: pad + gap * r + gap / 2 - 4, top: bar + 2, width: 8, height: 8, child: Container(decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle))),
          ...beads,
          if (widget.showDigits)
            for (var r = 0; r < widget.rods; r++)
              Positioned(left: pad + gap * r, top: h + 4, width: gap, child: Text('${d[r]}', textAlign: TextAlign.center, style: tx(30, w: FontWeight.w900, color: C.pd))),
        ]),
      ),
    );
  }

  Widget _bead(String id, double cx, double cy, Color color, VoidCallback tap) => AnimatedPositioned(
        key: ValueKey(id),
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        left: cx - beadW / 2,
        top: cy - beadH / 2,
        width: beadW,
        height: beadH,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(beadH / 2),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), offset: const Offset(0, 3))],
            ),
          ),
        ),
      );
}
