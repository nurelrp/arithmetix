import 'package:arithmetix/abacus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('tapping beads sets the number', (t) async {
    var v = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 400, height: 400, child: Abacus(rods: 2, onChanged: (x) => v = x))))));
    // bead centers in abacus units, mapped to screen through the FittedBox
    final box = t.getRect(find.byType(Abacus));
    const w = AbacusState.pad * 2 + AbacusState.gap * 2, h = AbacusState.h;
    final scale = (box.width / w) < (box.height / h) ? box.width / w : box.height / h;
    final origin = box.center - Offset(w * scale / 2, h * scale / 2);
    Offset at(double x, double y) => origin + Offset(x * scale, y * scale);
    double rodX(int r) => AbacusState.pad + AbacusState.gap * r + AbacusState.gap / 2;
    double lowerOff(int j) => AbacusState.h - 22 - AbacusState.beadH / 2 - (3 - j) * AbacusState.beadH;

    await t.tapAt(at(rodX(1), lowerOff(2))); // third lower bead on units → 3
    await t.pumpAndSettle();
    expect(v, 3);
    await t.tapAt(at(rodX(1), 38)); // the five on units → 8
    await t.pumpAndSettle();
    expect(v, 8);
    await t.tapAt(at(rodX(0), lowerOff(1))); // two on tens → 28
    await t.pumpAndSettle();
    expect(v, 28);
    // tapping the first active lower bead on units drops all of them → 25
    await t.tapAt(at(rodX(1), AbacusState.bar + 12 + AbacusState.beadH / 2));
    await t.pumpAndSettle();
    expect(v, 25);
  });
}
