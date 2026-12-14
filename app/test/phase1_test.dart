// Logic of version 1.3.0: mistakes review, placement test, quests, streak freeze, progress merge, «Молния».
import 'dart:math' as math;
import 'package:arithmetix/blitz.dart';
import 'package:arithmetix/cloud.dart';
import 'package:arithmetix/course.dart';
import 'package:arithmetix/mistakes.dart';
import 'package:arithmetix/placement.dart';
import 'package:arithmetix/quests.dart';
import 'package:arithmetix/save.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    save.fromJson({});
    save.tick();
  });

  test('a mistake is reviewed today, then in 1 and 3 days, and leaves after three right answers', () {
    const e = Ex(ExKind.mental, prompt: '47 + 9 = ?', answer: 56);
    addMistake(e);
    expect(dueMistakes, 1);
    final r1 = reviewLesson().make(math.Random(1));
    expect(r1.single.prompt, '47 + 9 = ?');
    expect(r1.single.answer, 56);
    reviewed(r1.single, right: true);
    expect(dueMistakes, 0, reason: 'next review tomorrow');
    save.mistakes.single['d'] = dayKey(); // a day passes
    reviewed(mistakeFromJson(save.mistakes.single), right: true);
    save.mistakes.single['d'] = dayKey(); // three more days
    reviewed(mistakeFromJson(save.mistakes.single), right: true);
    expect(save.mistakes, isEmpty);
    expect(save.fixed, 1);
    expect(save.qFixed, 1);
  });

  test('a wrong review starts the mistake over; the same mistake is not kept twice', () {
    const e = Ex(ExKind.setAbacus, prompt: 'x', answer: 7);
    addMistake(e);
    addMistake(e);
    expect(save.mistakes.length, 1);
    final ex = mistakeFromJson(save.mistakes.single);
    expect(ex.prompt, contains('7')); // the words are rebuilt in the current language
    reviewed(ex, right: true);
    reviewed(ex, right: false);
    expect(save.mistakes.single['b'], 0);
  });

  test('the mistakes list is limited', () {
    for (var k = 0; k < maxMistakes + 10; k++) {
      addMistake(Ex(ExKind.mental, prompt: '$k + 1 = ?', answer: k + 1));
    }
    expect(save.mistakes.length, maxMistakes);
    expect(save.mistakes.last['a'], maxMistakes + 10);
  });

  test('placement: units before the first miss open, per track', () {
    final exs = placementLesson().make(math.Random(3));
    expect(exs.length, abacusTrack.units.length + mentalTrack.units.length);
    expect(exs.every((e) => e.graded), isTrue);
    final opened = applyPlacement({'abacus:0': true, 'abacus:1': true, 'abacus:2': false, 'abacus:3': true, 'mental:0': false});
    final want = abacusTrack.units[0].lessons.length + abacusTrack.units[1].lessons.length;
    expect(opened, want);
    expect(save.done, containsAll(abacusTrack.units[1].lessons.map((l) => l.id)));
    expect(save.done.contains(abacusTrack.units[3].lessons.first.id), isFalse);
    expect(save.done.contains(mentalTrack.lessons.first.id), isFalse);
  });

  test('three different quests a day, the same all day; rewards are taken once', () {
    expect(save.quests.length, 3);
    expect(save.quests.toSet().length, 3);
    expect(pickQuests('2026-12-14', hasMistakes: false), pickQuests('2026-12-14', hasMistakes: false));
    expect(pickQuests('2026-12-14', hasMistakes: false), isNot(contains(7)), reason: 'no «fix mistakes» quest without mistakes');
    save.quests = [0, 4, 5];
    expect(claimQuest(0), 0);
    save.finish('a1', 15, flawless: true);
    save.finish('a2', 15, flawless: false);
    final gems = save.gems;
    expect(claimQuest(0), questList[0].gems);
    expect(claimQuest(0), 0);
    expect(claimQuest(4), questList[4].gems);
    expect(save.gems, gems + questList[0].gems + questList[4].gems);
  });

  test('a freeze keeps the streak over a missed day, without one it breaks', () {
    String ago(int d) => dayKey(bishkekNow().subtract(Duration(days: d)));
    save
      ..streak = 5
      ..lastDay = ago(2)
      ..freezes = 1;
    save.tick();
    expect(save.streak, 5);
    expect(save.freezes, 0);
    expect(save.freezeUsed, 1);
    save
      ..lastDay = ago(3)
      ..freezes = 1;
    save.tick();
    expect(save.streak, 0, reason: 'two missed days, one freeze');
  });

  test('achievements are announced once', () {
    save.finish('a1', 15, flawless: true);
    expect(newAchievements().map((a) => a.id), contains('first'));
    expect(newAchievements(), isEmpty);
  });

  test('signing in keeps what was earned on both sides', () {
    final phone = Save()
      ..fromJson({})
      ..done = {'a1'}
      ..xp = 30
      ..gems = 5
      ..owned = {1}
      ..updated = 2000;
    final cloud = (Save()
          ..fromJson({})
          ..done = {'a1', 'a2', 'a3'}
          ..xp = 200
          ..gems = 80
          ..blitzBest = 12
          ..updated = 1000)
        .toJson(withAccount: false);
    mergeProgress(phone, cloud);
    expect(phone.done, {'a1', 'a2', 'a3'});
    expect(phone.xp, 200);
    expect(phone.gems, 80);
    expect(phone.blitzBest, 12);
    expect(phone.owned, {1});
  });

  test('«Молния» examples are right and stay whole and positive', () {
    final r = math.Random(5);
    for (var score = 0; score < 40; score++) {
      for (var k = 0; k < 50; k++) {
        final (q, a) = blitzExample(r, score);
        expect(a, greaterThan(0), reason: q);
        final m = RegExp(r'^(\d+) ([+−×÷]) (\d+)$').firstMatch(q)!;
        final x = int.parse(m[1]!), y = int.parse(m[3]!);
        final want = switch (m[2]) { '+' => x + y, '−' => x - y, '×' => x * y, _ => x ~/ y };
        if (m[2] == '÷') expect(x % y, 0, reason: q);
        expect(a, want, reason: q);
      }
    }
  });
}
