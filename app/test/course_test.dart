import 'dart:math' as math;
import 'package:arithmetix/abacus.dart';
import 'package:arithmetix/course.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formula classes follow the soroban rules', () {
    expect(classify(1, 3), F.direct); // 1 + 3 = 4
    expect(classify(3, 4), F.five); // +4 = +5 − 1
    expect(classify(6, 2), F.direct); // 6 + 2 = 8
    expect(classify(8, 3), F.ten); // +3 = +10 − 7: 8 − 7 directly
    expect(classify(5, 6), F.tenFive); // +6 = +10 − 4, and −4 from 5 needs the five
    expect(classify(7, -4), F.five); // −4 = −5 + 1
    expect(classify(4, -3), F.direct);
    expect(classify(12, -5), F.ten); // 2 − 5: −10 + 5
    expect(classify(13, -6), F.tenFive); // 3 − 6: −10 + 4 needs the five
  });

  test('every lesson builds solvable exercises', () {
    for (final t in tracks) {
      for (final l in t.lessons) {
        for (var seed = 0; seed < 30; seed++) {
          final exs = l.make(math.Random(seed));
          expect(exs.where((e) => e.graded).length, greaterThanOrEqualTo(7), reason: l.id);
          for (final e in exs) {
            switch (e.kind) {
              case ExKind.readAbacus || ExKind.choice:
                expect(e.options, contains(e.answer), reason: l.id);
                expect(e.options.toSet().length, e.options.length, reason: l.id);
              case ExKind.flash:
                expect(sum(e.numbers), e.answer, reason: l.id);
                expect(e.answer, greaterThanOrEqualTo(0), reason: l.id);
              case ExKind.calcAbacus:
                expect(e.answer, greaterThanOrEqualTo(0), reason: l.id);
                expect('${e.answer}'.length, lessThanOrEqualTo(e.rods), reason: '${l.id} ${e.prompt}');
              default:
            }
          }
        }
      }
    }
  });

  test('abacus chains use their formula and stay on the abacus', () {
    final r = math.Random(7);
    for (var k = 0; k < 300; k++) {
      final c = chain(r, allowed: {F.direct, F.five}, focus: F.five, steps: 3, minus: true);
      var v = c.first;
      var hit = false;
      for (final d in c.skip(1)) {
        final f = classify(v, d);
        expect({F.direct, F.five}, contains(f));
        if (f == F.five) hit = true;
        v += d;
        expect(v, inInclusiveRange(0, 9));
      }
      expect(hit, isTrue);
    }
  });

  test('abacus digits', () {
    expect(digitsOf(27, 2), [2, 7]);
    expect(digitsOf(5, 3), [0, 0, 5]);
    expect(abacusValue([3, 0, 9]), 309);
  });
}
