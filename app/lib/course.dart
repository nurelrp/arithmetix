// The course: two tracks (abacus and mental tricks), units of lessons, and the exercise generator.
// Abacus examples follow the soroban method: every step is checked against the formula it needs on the units rod
// («просто», «помощь пятёрки», «помощь десятки»), so a lesson trains exactly its rule.
import 'dart:math' as math;
import 'i18n.dart';

enum ExKind { teach, setAbacus, readAbacus, calcAbacus, mental, flash, choice }

class Ex {
  final ExKind kind;
  final String prompt;
  final int answer;
  final int rods;
  final int value; // what a read-only abacus shows
  final List<int> options;
  final List<int> numbers; // flash: signed numbers shown one by one
  final double interval;
  final String title, text; // teach cards
  final bool showDigits;
  final String tag; // review: the mistake key; placement: the unit tested
  const Ex(this.kind, {this.prompt = '', this.answer = 0, this.rods = 1, this.value = 0, this.options = const [], this.numbers = const [], this.interval = 1.1, this.title = '', this.text = '', this.showDigits = false, this.tag = ''});
  Ex tagged(String t) => Ex(kind, prompt: prompt, answer: answer, rods: rods, value: value, options: options, numbers: numbers, interval: interval, title: title, text: text, showDigits: showDigits, tag: t);
  bool get graded => kind != ExKind.teach;
}

// Titles and tips are kept in Russian and translated when shown (see i18n.dart).
class Lesson {
  final String id, ruTitle, ruTip;
  final List<Ex> Function(math.Random r) make;
  const Lesson(this.id, this.ruTitle, this.ruTip, this.make);
  String get title => tr(ruTitle);
  String get tip => tr(ruTip);
}

class Unit {
  final String ruTitle, ruSubtitle;
  final List<Lesson> lessons;
  const Unit(this.ruTitle, this.ruSubtitle, this.lessons);
  String get title => tr(ruTitle);
  String get subtitle => tr(ruSubtitle);
}

class Track {
  final String id, ruTitle;
  final List<Unit> units;
  const Track(this.id, this.ruTitle, this.units);
  String get title => tr(ruTitle);
  List<Lesson> get lessons => [for (final u in units) ...u.lessons];
}

// ---------- abacus formulas on the units rod ----------
enum F { direct, five, ten, tenFive }

bool _directAdd(int u, int d) => d < 5 ? (u % 5) + d <= 4 : u < 5 && (u % 5) + (d - 5) <= 4;
bool _directSub(int u, int d) => d < 5 ? (u % 5) >= d : u >= 5 && (u % 5) >= (d - 5);

F classify(int v, int d) {
  final u = v % 10;
  if (d > 0) {
    if (u + d >= 10) return _directSub(u, 10 - d) ? F.ten : F.tenFive;
    return _directAdd(u, d) ? F.direct : F.five;
  }
  final m = -d;
  if (u - m < 0) return _directAdd(u, 10 - m) ? F.ten : F.tenFive;
  return _directSub(u, m) ? F.direct : F.five;
}

String fmt(List<int> chain) {
  final b = StringBuffer('${chain.first}');
  for (final x in chain.skip(1)) {
    b.write(x >= 0 ? ' + $x' : ' − ${-x}');
  }
  return b.toString();
}

// A chain start, d1, d2… whose every step uses an allowed formula and at least one uses the focus formula.
List<int> chain(math.Random r, {required Set<F> allowed, required F focus, int steps = 2, bool plus = true, bool minus = false, int max = 9}) {
  for (var tries = 0; tries < 4000; tries++) {
    var v = r.nextInt(max == 9 ? 10 : max + 1);
    final out = [v];
    var hit = false;
    var ok = true;
    for (var s = 0; s < steps; s++) {
      final sign = plus && minus ? (r.nextBool() ? 1 : -1) : (plus ? 1 : -1);
      final d = (1 + r.nextInt(9)) * sign;
      final nv = v + d;
      if (nv < 0 || nv > max) {
        ok = false;
        break;
      }
      final f = classify(v, d);
      if (!allowed.contains(f)) {
        ok = false;
        break;
      }
      if (f == focus) hit = true;
      out.add(d);
      v = nv;
    }
    if (ok && hit) return out;
  }
  return [1, 1];
}

int sum(List<int> c) => c.fold(0, (a, b) => a + b);

List<int> _opts(math.Random r, int ans, {int spread = 10}) {
  final s = <int>{ans};
  final near = [ans + 1, ans - 1, ans + 10, ans - 10, ans + 2, ans - 2, ans + spread, ans - spread, ans + 5, ans - 5];
  near.shuffle(r);
  for (final x in near) {
    if (s.length == 4) break;
    if (x >= 0) s.add(x);
  }
  final l = s.toList()..shuffle(r);
  return l;
}

int _rand(math.Random r, int lo, int hi) => lo + r.nextInt(hi - lo + 1);

// ---------- lesson builders ----------
Lesson _numbers(String id, String title, String tip, int lo, int hi, int rods, {String? teach}) => Lesson(id, title, tip, (r) {
      final out = <Ex>[];
      if (teach != null) out.add(Ex(ExKind.teach, title: tr(title), text: tr(teach), rods: rods, value: _rand(r, lo, hi), showDigits: true));
      for (var i = 0; i < 9; i++) {
        final n = _rand(r, lo, hi);
        out.add(i.isEven
            ? Ex(ExKind.setAbacus, prompt: tr('Покажи на абакусе число {n}', {'n': n}), answer: n, rods: rods, showDigits: i < 2)
            : Ex(ExKind.readAbacus, prompt: tr('Какое число на абакусе?'), answer: n, rods: rods, value: n, options: _opts(r, n)));
      }
      return out;
    });

Lesson _calc(String id, String title, String tip, {required Set<F> allowed, required F focus, bool plus = true, bool minus = false, int steps = 2, int max = 9, String? teach, int mentalTail = 0}) =>
    Lesson(id, title, tip, (r) {
      final out = <Ex>[];
      if (teach != null) out.add(Ex(ExKind.teach, title: tr(title), text: tr(teach)));
      final rods = max > 9 ? 2 : 1;
      for (var i = 0; i < 8; i++) {
        final c = chain(r, allowed: allowed, focus: focus, steps: i < 3 ? 1 : steps, plus: plus, minus: minus, max: max);
        final a = sum(c);
        if (i >= 8 - mentalTail) {
          out.add(Ex(ExKind.mental, prompt: '${fmt(c)} = ?', answer: a));
        } else {
          out.add(Ex(ExKind.calcAbacus, prompt: fmt(c), answer: a, rods: rods + (a > 9 ? 0 : 0)));
        }
      }
      return out;
    });

Lesson _twoDigit(String id, String title, String tip, {bool plus = true, bool minus = false, String? teach}) => Lesson(id, title, tip, (r) {
      final out = <Ex>[];
      if (teach != null) out.add(Ex(ExKind.teach, title: tr(title), text: tr(teach)));
      for (var i = 0; i < 8; i++) {
        int a, b;
        final sub = minus && (!plus || r.nextBool());
        if (sub) {
          a = _rand(r, 30, 99);
          b = _rand(r, 11, a - 5);
        } else {
          a = _rand(r, 11, 79);
          b = _rand(r, 11, 99 - a);
        }
        out.add(Ex(ExKind.calcAbacus, prompt: sub ? '$a − $b' : '$a + $b', answer: sub ? a - b : a + b, rods: 2));
      }
      return out;
    });

Lesson _flash(String id, String title, String tip, {int count = 2, bool two = false, Set<F> allowed = const {F.direct}, double interval = 1.2, String? teach}) => Lesson(id, title, tip, (r) {
      final out = <Ex>[];
      if (teach != null) out.add(Ex(ExKind.teach, title: tr(title), text: tr(teach)));
      for (var i = 0; i < 7; i++) {
        List<int> nums;
        if (two) {
          var v = _rand(r, 10, 60);
          nums = [v];
          for (var k = 1; k < count; k++) {
            final canAdd = v <= 79, canSub = v >= 25;
            final d = canAdd && (!canSub || r.nextBool()) ? _rand(r, 10, math.min(40, 99 - v)) : -_rand(r, 10, math.min(40, v - 5));
            nums.add(d);
            v += d;
          }
        } else {
          nums = chain(r, allowed: allowed, focus: allowed.contains(F.ten) ? F.ten : allowed.contains(F.five) ? F.five : F.direct, steps: count - 1, minus: count > 2, max: allowed.contains(F.ten) ? 99 : 9);
        }
        out.add(Ex(ExKind.flash, prompt: tr('Запомни и сложи'), numbers: nums, answer: sum(nums), interval: interval - i * .03));
      }
      return out;
    });

// Bigger numbers on 3–4 rods: column by column, left to right.
Lesson _bigCalc(String id, String title, String tip, {required int digits, String? teach}) => Lesson(id, title, tip, (r) {
      final out = <Ex>[];
      if (teach != null) out.add(Ex(ExKind.teach, title: tr(title), text: tr(teach)));
      final top = math.pow(10, digits).toInt() - 1, low = math.pow(10, digits - 1).toInt();
      for (var i = 0; i < 7; i++) {
        final sub = i.isOdd;
        final a = _rand(r, low + low ~/ 2, top - low ~/ 2);
        final b = sub ? _rand(r, low ~/ 10 + 1, a - low) : _rand(r, low ~/ 10 + 1, top - a);
        out.add(Ex(ExKind.calcAbacus, prompt: sub ? '$a − $b' : '$a + $b', answer: sub ? a - b : a + b, rods: digits));
      }
      return out;
    });

// Mental tricks: a teach card with the rule and a worked example, then 8 questions (keypad and choice).
Lesson _trick(String id, String title, String tip, String rule, (String, int) Function(math.Random r) q) => Lesson(id, title, tip, (r) {
      final ex = q(r);
      final out = <Ex>[Ex(ExKind.teach, title: tr(title), text: '${tr(rule)}\n\n${tr('Пример:')} ${ex.$1} = ${ex.$2}')];
      for (var i = 0; i < 8; i++) {
        final (p, a) = q(r);
        out.add(i % 3 == 2 ? Ex(ExKind.choice, prompt: '$p = ?', answer: a, options: _opts(r, a)) : Ex(ExKind.mental, prompt: '$p = ?', answer: a));
      }
      return out;
    });

// The multiplication table for the given numbers, and division as its reverse.
(String, int) Function(math.Random) _times(int lo, int hi) => (r) {
      final a = _rand(r, lo, hi), b = _rand(r, 2, 9);
      return r.nextBool() ? ('$a × $b', a * b) : ('$b × $a', a * b);
    };
(String, int) Function(math.Random) _divide(int lo, int hi) => (r) {
      final b = _rand(r, lo, hi), c = _rand(r, 2, 9);
      return ('${b * c} ÷ $b', c);
    };

// ---------- the course ----------
final abacusTrack = Track('abacus', 'Абакус', [
  Unit('Знакомство с абакусом', 'Как записать число бусинами', [
    _numbers('a1', 'Числа 1–4', 'Нижние бусины — по одной. Подними к перекладине столько, сколько нужно.', 1, 4, 1,
        teach: 'Это абакус. Нижние бусины стоят по 1. Бусина считается, когда касается перекладины.'),
    _numbers('a2', 'Пятёрка и 6–9', 'Верхняя бусина — это пять! 7 = верхняя + две нижние.', 5, 9, 1, teach: 'Верхняя бусина стоит 5. Опусти её к перекладине, и добавь нижние: 5 + 2 = 7.'),
    _numbers('a3', 'Числа до 99', 'Правый стержень — единицы, левый — десятки.', 10, 99, 2, teach: 'Каждый стержень — это разряд. Справа единицы, левее десятки. 27: на десятках 2, на единицах 7.'),
    _numbers('a4', 'Числа до 999', 'Третий стержень справа — сотни.', 100, 999, 3),
  ]),
  Unit('Просто', 'Сложение и вычитание без формул', [
    _calc('b1', 'Прибавляем', 'Сначала поставь первое число, потом добавляй бусины.', allowed: {F.direct}, focus: F.direct, teach: 'Поставь первое число на абакус. Чтобы прибавить, подними к перекладине нужные бусины. Ответ — число на абакусе.'),
    _calc('b2', 'Вычитаем', 'Чтобы вычесть, отодвинь бусины от перекладины.', allowed: {F.direct}, focus: F.direct, plus: false, minus: true),
    _calc('b3', 'Цепочки', 'Делай по одному шагу и смотри на абакус.', allowed: {F.direct}, focus: F.direct, minus: true, steps: 3),
  ]),
  Unit('Помощь пятёрки', 'Когда не хватает нижних бусин', [
    _calc('c1', 'Прибавляем с пятёркой', '+4 = +5 − 1. Опусти пятёрку и убери одну нижнюю.', allowed: {F.direct, F.five}, focus: F.five,
        teach: 'Если нижних бусин не хватает, зови пятёрку на помощь. +4 = +5 − 1, +3 = +5 − 2, +2 = +5 − 3, +1 = +5 − 4.'),
    _calc('c2', 'Вычитаем с пятёркой', '−4 = −5 + 1. Подними пятёрку и добавь одну нижнюю.', allowed: {F.direct, F.five}, focus: F.five, plus: false, minus: true,
        teach: 'Вычитаем наоборот: −4 = −5 + 1, −3 = −5 + 2, −2 = −5 + 3, −1 = −5 + 4.'),
    _calc('c3', 'Смешиваем', 'Подумай: хватает бусин или нужна пятёрка?', allowed: {F.direct, F.five}, focus: F.five, minus: true, steps: 3, mentalTail: 2),
  ]),
  Unit('Помощь десятки', 'Переход через десяток', [
    _calc('d1', 'Прибавляем с десяткой', '+9 = +10 − 1. Добавь бусину на десятках и убери одну на единицах.', allowed: {F.direct, F.five, F.ten}, focus: F.ten, max: 18,
        teach: 'Когда на единицах не хватает места, добавь десяток и убери лишнее: +9 = +10 − 1, +8 = +10 − 2, +7 = +10 − 3 … +1 = +10 − 9.'),
    _calc('d2', 'Вычитаем с десяткой', '−9 = −10 + 1. Убери бусину на десятках и добавь одну на единицах.', allowed: {F.direct, F.five, F.ten}, focus: F.ten, plus: false, minus: true, max: 18,
        teach: 'Вычитаем через десяток: −9 = −10 + 1, −8 = −10 + 2, −7 = −10 + 3 … −1 = −10 + 9.'),
    _calc('d3', 'Десятка и пятёрка', 'Самые хитрые: +6 = +10 − 5 + 1. Не спеши!', allowed: {F.direct, F.five, F.ten, F.tenFive}, focus: F.tenFive, minus: true, max: 18,
        teach: 'Иногда нужны обе подруги сразу. Например, 5 + 6: прибавь десяток, а чтобы убрать 4, позови пятёрку: −4 = −5 + 1.'),
    _calc('d4', 'Все формулы', 'Ты знаешь все правила. Покажи класс!', allowed: {F.direct, F.five, F.ten, F.tenFive}, focus: F.ten, minus: true, steps: 3, max: 30, mentalTail: 2),
  ]),
  Unit('Двузначные числа', 'Считаем на двух стержнях', [
    _twoDigit('e1', 'Сложение', 'Сначала десятки, потом единицы — слева направо.', teach: 'На абакусе считают слева направо: сначала прибавь десятки, потом единицы. 34 + 25: +2 на десятках, +5 на единицах.'),
    _twoDigit('e2', 'Вычитание', 'Тоже слева направо: десятки, потом единицы.', plus: false, minus: true),
    _twoDigit('e3', 'Вперемешку', 'Смотри на знак перед числом.', minus: true),
  ]),
  Unit('Абакус в уме', 'Ментальный счёт: представь абакус', [
    _flash('f1', 'Два числа', 'Представь абакус и двигай бусины в голове.', count: 2, allowed: {F.direct},
        teach: 'Теперь абакуса нет — он у тебя в голове. Числа появятся по одному. Двигай воображаемые бусины и назови ответ.'),
    _flash('f2', 'Три числа', 'Не спеши, держи картинку абакуса.', count: 3, allowed: {F.direct, F.five}),
    _flash('f3', 'Четыре числа', 'Пятёрка и десятка тоже работают в уме.', count: 4, allowed: {F.direct, F.five, F.ten}, interval: 1.0),
    _flash('f4', 'Двузначные', 'Десятки и единицы — два стержня в голове.', count: 3, two: true, interval: 1.4),
  ]),
  Unit('Тысячи', 'Четыре и пять стержней', [
    _numbers('g1', 'Числа до 9999', 'Четвёртый стержень справа — тысячи.', 1000, 9999, 4,
        teach: 'Каждый стержень левее в 10 раз старше. Четвёртый справа — тысячи: 2025 — это 2 тысячи, 0 сотен, 2 десятка и 5 единиц.'),
    _numbers('g2', 'Пятизначные числа', 'Пятый стержень справа — десятки тысяч.', 10000, 99999, 5),
    _bigCalc('g3', 'Трёхзначные', 'Считай слева направо: сотни, десятки, единицы.', digits: 3,
        teach: 'Большие числа считаем так же, слева направо: сначала сотни, потом десятки, потом единицы. 352 + 214: +2 на сотнях, +1 на десятках, +4 на единицах.'),
    _bigCalc('g4', 'Четырёхзначные', 'Тысячи, сотни, десятки, единицы — по очереди.', digits: 4),
  ]),
  Unit('Олимпиадный флеш', 'Длинные цепочки, как на соревнованиях', [
    _flash('h1', 'Пять чисел', 'Держи в голове только сумму, а не все числа.', count: 5, allowed: {F.direct, F.five, F.ten, F.tenFive}, interval: 1.1,
        teach: 'На олимпиадах числа идут длинной цепочкой. Не запоминай их — после каждого числа двигай воображаемые бусины и держи в голове только сумму.'),
    _flash('h2', 'Семь чисел', 'Ровный темп: одно число — одно движение.', count: 7, allowed: {F.direct, F.five, F.ten, F.tenFive}, interval: 1.0),
    _flash('h3', 'Десять чисел', 'Как на настоящей олимпиаде!', count: 10, allowed: {F.direct, F.five, F.ten, F.tenFive}, interval: .9),
    _flash('h4', 'Пять двузначных', 'Два стержня в голове, пять чисел подряд.', count: 5, two: true, interval: 1.3),
  ]),
]);

final mentalTrack = Track('mental', 'Быстрый счёт', [
  Unit('Сложение и вычитание', 'Приёмы без абакуса', [
    _trick('m1', 'Плюс 9', 'Прибавь 10 и отними 1.', 'Прибавить 9 — это прибавить 10 и отнять 1.', (r) {
      final a = _rand(r, 12, 89);
      return ('$a + 9', a + 9);
    }),
    _trick('m2', 'Минус 9', 'Отними 10 и прибавь 1.', 'Отнять 9 — это отнять 10 и прибавить 1.', (r) {
      final a = _rand(r, 20, 99);
      return ('$a − 9', a - 9);
    }),
    _trick('m3', 'Круглые числа', 'Меняются только десятки.', 'Прибавляем круглое число — меняются только десятки: 47 + 30 = 77.', (r) {
      final a = _rand(r, 11, 69), b = _rand(r, 1, (99 - a) ~/ 10) * 10;
      return r.nextBool() ? ('$a + $b', a + b) : ('${a + b} − $b', a);
    }),
    _trick('m4', 'Двузначные в уме', 'Сначала десятки, потом единицы.', 'Складываем по частям: 36 + 47 = 36 + 40 + 7 = 83.', (r) {
      final a = _rand(r, 15, 59), b = _rand(r, 15, 99 - a);
      return ('$a + $b', a + b);
    }),
  ]),
  Unit('Таблица умножения', 'Основа быстрого счёта', [
    _trick('t1', 'Умножаем на 2–5', 'Умножение — это сложение одинаковых чисел.', 'Умножить — значит сложить одинаковые числа: 4 × 3 = 4 + 4 + 4 = 12.', _times(2, 5)),
    _trick('t2', 'Умножаем на 6–9', 'Поменяй числа местами, если так легче.', 'Если трудно, поменяй числа местами — ответ не изменится: 7 × 6 = 6 × 7 = 42. А 9 × 6 = 60 − 6 = 54.', _times(6, 9)),
    _trick('t3', 'Вся таблица', 'Отвечай быстро — таблицу нужно знать наизусть.', 'Теперь вся таблица вперемешку. Чем быстрее вспоминаешь ответ, тем быстрее считаешь всё остальное.', _times(2, 9)),
  ]),
  Unit('Деление', 'Умножение наоборот', [
    _trick('v1', 'Делим на 2–5', 'Вспомни таблицу умножения.', 'Деление — это умножение наоборот: 20 ÷ 4 = 5, потому что 5 × 4 = 20.', _divide(2, 5)),
    _trick('v2', 'Делим на 6–9', 'Какое число умножить на делитель?', 'Спроси себя: на сколько умножить делитель, чтобы получилось делимое? 56 ÷ 8 = 7, потому что 7 × 8 = 56.', _divide(6, 9)),
    _trick('v3', 'Двузначное на однозначное', 'Раздели на удобные части.', 'Разбей число на удобные части: 84 ÷ 4 = 80 ÷ 4 + 4 ÷ 4 = 20 + 1 = 21.', (r) {
      final b = _rand(r, 2, 8), c = _rand(r, 11, 99 ~/ b);
      return ('${b * c} ÷ $b', c);
    }),
  ]),
  Unit('Умножение', 'Хитрые приёмы', [
    _trick('n1', 'Умножаем на 5', 'Умножь на 10 и раздели пополам.', 'Умножить на 5 — это умножить на 10 и разделить пополам: 48 × 5 = 480 : 2 = 240.', (r) {
      final a = _rand(r, 6, 49) * 2;
      return ('$a × 5', a * 5);
    }),
    _trick('n2', 'Умножаем на 11', 'Раздвинь цифры и вставь их сумму.', 'Двузначное число × 11: раздвинь цифры и вставь между ними их сумму. 36 × 11 = 3 (3+6) 6 = 396. Если сумма больше 9, единицу переносим.', (r) {
      final a = _rand(r, 12, 98);
      return ('$a × 11', a * 11);
    }),
    _trick('n3', 'Умножаем на 9', 'Умножь на 10 и отними число.', 'Умножить на 9 — это умножить на 10 и отнять само число: 23 × 9 = 230 − 23 = 207.', (r) {
      final a = _rand(r, 12, 59);
      return ('$a × 9', a * 9);
    }),
    _trick('n4', 'На 4 и на 8', 'Удваивай: ×4 — два раза, ×8 — три раза.', 'Умножить на 4 — удвоить два раза. На 8 — три раза: 17 × 8: 34, 68, 136.', (r) {
      final a = _rand(r, 11, 45), k = r.nextBool() ? 4 : 8;
      return ('$a × $k', a * k);
    }),
    _trick('n5', 'Умножаем на 25', 'Умножь на 100 и раздели на 4.', 'Умножить на 25 — это умножить на 100 и разделить на 4: 36 × 25 = 3600 : 4 = 900.', (r) {
      final a = _rand(r, 2, 30) * 4;
      return ('$a × 25', a * 25);
    }),
  ]),
  Unit('Большие числа', 'Для настоящих мастеров', [
    _trick('o1', 'Квадрат числа на 5', 'Десятки × следующее число, потом допиши 25.', 'Число на 5 в квадрате: умножь десятки на следующее число и допиши 25. 35² = 3 × 4 = 12 → 1225.', (r) {
      final a = _rand(r, 1, 9) * 10 + 5;
      return ('$a²', a * a);
    }),
    _trick('o2', 'Около сотни', 'Считай, сколько не хватает до 100.', 'Числа около 100: 97 × 96. Не хватает 3 и 4. 97 − 4 = 93, а 3 × 4 = 12. Ответ 9312.', (r) {
      final a = _rand(r, 90, 99), b = _rand(r, 90, 99);
      return ('$a × $b', a * b);
    }),
    _trick('o3', 'Двузначное × однозначное', 'Десятки отдельно, единицы отдельно.', 'Разбей число: 23 × 4 = 20 × 4 + 3 × 4 = 80 + 12 = 92.', (r) {
      final a = _rand(r, 12, 49), b = _rand(r, 3, 9);
      return ('$a × $b', a * b);
    }),
  ]),
]);

final tracks = [abacusTrack, mentalTrack];
