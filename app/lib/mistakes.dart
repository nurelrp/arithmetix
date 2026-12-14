// «Работа над ошибками»: every exercise answered wrong in a lesson is kept and comes back for review.
// Spaced like flash cards: a new mistake is due today; solved on the first try it comes back in 1 day,
// then in 3 days; solved a third time it is learned and leaves the list. A wrong answer starts it over.
import 'dart:math' as math;
import 'course.dart';
import 'i18n.dart';
import 'save.dart';

const maxMistakes = 40;
const _gaps = [0, 1, 3]; // days until the next review after 0, 1, 2 right answers

// The words of a prompt are rebuilt in the current language; the numbers are kept.
String mistakeKey(Ex e) => '${e.kind.index}|${e.answer}|${e.value}|${e.numbers.join(',')}|${_math(e)}';
String _math(Ex e) => switch (e.kind) { ExKind.mental || ExKind.choice || ExKind.calcAbacus => e.prompt, _ => '' };

Map<String, dynamic> mistakeToJson(Ex e) => {
      'key': mistakeKey(e),
      'k': e.kind.index,
      'a': e.answer,
      'r': e.rods,
      'v': e.value,
      'o': e.options,
      'n': e.numbers,
      'i': e.interval,
      'p': _math(e),
      'b': 0,
      'd': dayKey(),
    };

Ex mistakeFromJson(Map<String, dynamic> m) {
  final kind = ExKind.values[(m['k'] as num).toInt()];
  final a = (m['a'] as num).toInt();
  List<int> ints(String k) => [for (final x in (m[k] as List? ?? const [])) (x as num).toInt()];
  final prompt = switch (kind) {
    ExKind.setAbacus => tr('Покажи на абакусе число {n}', {'n': a}),
    ExKind.readAbacus => tr('Какое число на абакусе?'),
    ExKind.flash => tr('Запомни и сложи'),
    _ => '${m['p']}',
  };
  return Ex(kind, prompt: prompt, answer: a, rods: (m['r'] as num).toInt(), value: (m['v'] as num).toInt(), options: ints('o'), numbers: ints('n'), interval: (m['i'] as num).toDouble(), tag: '${m['key']}');
}

bool _due(Map<String, dynamic> m) => '${m['d']}'.compareTo(dayKey()) <= 0;
int get dueMistakes => save.mistakes.where(_due).length;

// A wrong answer in a lesson: kept (or started over if it was already in the list).
void addMistake(Ex e) {
  if (!e.graded) return;
  final k = mistakeKey(e);
  save.mistakes.removeWhere((m) => m['key'] == k);
  save.mistakes.add(mistakeToJson(e));
  if (save.mistakes.length > maxMistakes) save.mistakes.removeRange(0, save.mistakes.length - maxMistakes);
}

// The review result for one exercise (its tag is the mistake key).
void reviewed(Ex e, {required bool right}) {
  final i = save.mistakes.indexWhere((m) => m['key'] == e.tag);
  if (i < 0) return;
  final m = save.mistakes[i];
  if (!right) {
    m['b'] = 0;
    m['d'] = dayKey(bishkekNow().add(const Duration(days: 1)));
    return;
  }
  final b = (m['b'] as num).toInt() + 1;
  if (b >= _gaps.length) {
    save.mistakes.removeAt(i);
    save.fixed++;
    save.qFixed++;
  } else {
    m['b'] = b;
    m['d'] = dayKey(bishkekNow().add(Duration(days: _gaps[b])));
  }
}

// Today's review: up to 10 due exercises, oldest first.
Lesson reviewLesson() => Lesson('review', 'Работа над ошибками', 'Не спеши: этот пример уже был трудным. Теперь ты справишься!', (r) {
      final due = save.mistakes.where(_due).take(10).map(mistakeFromJson).toList();
      return due..shuffle(math.Random(r.nextInt(1 << 30)));
    });
