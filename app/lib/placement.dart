// The placement test: one question from each unit of both tracks, in course order. A wrong answer ends that
// track's part of the test; every unit before it counts as known, and its lessons open as done.
import 'dart:math' as math;
import 'course.dart';
import 'save.dart';

// Questions tagged «track:unit». The question comes from the unit's last lesson: if that is solved, the unit is known.
Lesson placementLesson() => Lesson('placement', 'Тест на уровень', 'Не знаешь — не угадывай. Тест подберёт уроки под тебя.', (r) {
      final out = <Ex>[];
      for (final t in tracks) {
        for (var u = 0; u < t.units.length; u++) {
          final exs = t.units[u].lessons.last.make(math.Random(r.nextInt(1 << 30))).where((e) => e.graded).toList();
          out.add(exs[exs.length ~/ 2].tagged('${t.id}:$u'));
        }
      }
      return out;
    });

String placementTrack(Ex e) => e.tag.split(':').first;
int placementUnit(Ex e) => int.parse(e.tag.split(':').last);

// Results: tag → right. Returns how many lessons were opened.
int applyPlacement(Map<String, bool> results) {
  var opened = 0;
  for (final t in tracks) {
    for (var u = 0; u < t.units.length; u++) {
      if (results['${t.id}:$u'] != true) break;
      for (final l in t.units[u].lessons) {
        if (save.done.add(l.id)) opened++;
      }
    }
  }
  return opened;
}
