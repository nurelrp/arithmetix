import 'dart:math' as math;
import 'package:arithmetix/course.dart';
import 'package:arithmetix/i18n.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => appLang.value = Lang.ru);

  test('every lesson title, tip and teach card is translated into Kyrgyz and English', () {
    for (final l in [Lang.ky, Lang.en]) {
      appLang.value = l;
      for (final t in tracks) {
        if (l == Lang.en) expect(t.title, isNot(t.ruTitle), reason: t.ruTitle);
        for (final u in t.units) {
          expect(u.title == u.ruTitle && l == Lang.en, isFalse, reason: u.ruTitle);
          for (final les in u.lessons) {
            final cyr = RegExp('[А-Яа-яЁё]');
            if (l == Lang.en) {
              expect(cyr.hasMatch(les.title), isFalse, reason: les.ruTitle);
              expect(cyr.hasMatch(les.tip), isFalse, reason: les.ruTip);
              for (final e in les.make(math.Random(1))) {
                expect(cyr.hasMatch(e.title + e.text + e.prompt), isFalse, reason: '${les.id}: ${e.title} ${e.text} ${e.prompt}');
              }
            } else {
              expect(les.title, isNot(equals('')));
            }
          }
        }
      }
    }
  });

  test('placeholders and day words', () {
    appLang.value = Lang.ru;
    expect(tr('Раздел {n}', {'n': 2}), 'Раздел 2');
    expect(daysWord(1), 'день');
    expect(daysWord(3), 'дня');
    expect(daysWord(11), 'дней');
    appLang.value = Lang.ky;
    expect(tr('Раздел {n}', {'n': 2}), '2-бөлүм');
    expect(daysWord(5), 'күн');
    appLang.value = Lang.en;
    expect(tr('Серия: {n} {d} подряд!', {'n': 1, 'd': daysWord(1)}), 'Streak: 1 day in a row!');
    expect(tr('Нет такой строки'), 'Нет такой строки'); // falls back to Russian
  });
}
