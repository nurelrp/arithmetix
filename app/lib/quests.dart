// Daily quests (three a day, picked in save.dart, rewarded with gems) and achievements (earned once, for good).
import 'package:material_ui/material_ui.dart';
import 'course.dart';
import 'i18n.dart';
import 'save.dart';
import 'theme.dart';

class Quest {
  final String ruText;
  final IconData icon;
  final int goal, gems;
  final int Function(Save s) now;
  const Quest(this.ruText, this.icon, this.goal, this.gems, this.now);
  String get text => tr(ruText);
}

// The id is the position in this list (save.quests keeps ids), so add new quests only at the end.
final questList = <Quest>[
  Quest('Пройди 2 урока', Icons.school_rounded, 2, 10, (s) => s.qLessons),
  Quest('Пройди 3 урока', Icons.school_rounded, 3, 15, (s) => s.qLessons),
  Quest('Набери 30 опыта', Icons.bolt_rounded, 30, 10, (s) => s.todayXp),
  Quest('Набери 50 опыта', Icons.bolt_rounded, 50, 15, (s) => s.todayXp),
  Quest('Пройди урок без ошибок', Icons.verified_rounded, 1, 15, (s) => s.qPerfect),
  Quest('Сыграй в «Молнию»', Icons.flash_on_rounded, 1, 10, (s) => s.qBlitz),
  Quest('Реши 15 примеров в «Молнии»', Icons.flash_on_rounded, 15, 20, (s) => s.qBlitzBest),
  Quest('Исправь 3 ошибки', Icons.healing_rounded, 3, 15, (s) => s.qFixed),
];

List<Quest> get todayQuests => [for (final q in save.quests) if (q >= 0 && q < questList.length) questList[q]];
bool questDone(int id) => questList[id].now(save) >= questList[id].goal;

// Takes the reward; returns the gems added (0 when not done or already taken).
int claimQuest(int id) {
  if (!questDone(id) || save.claimed.contains(id)) return 0;
  save.claimed.add(id);
  save.gems += questList[id].gems;
  return questList[id].gems;
}

int get questsToClaim => save.quests.where((q) => questDone(q) && !save.claimed.contains(q)).length;

// ---------- achievements ----------
class Achievement {
  final String id, ruTitle, ruText;
  final IconData icon;
  final Color color;
  final int goal;
  final int Function(Save s) now;
  const Achievement(this.id, this.ruTitle, this.ruText, this.icon, this.color, this.goal, this.now);
  String get title => tr(ruTitle);
  String get text => tr(ruText);
  bool get earned => now(save) >= goal;
}

int _trackDone(Track t) => t.lessons.where((l) => save.done.contains(l.id)).length;

final achievements = <Achievement>[
  Achievement('first', 'Первый шаг', 'Пройди первый урок', Icons.flag_rounded, C.p, 1, (s) => s.lessons),
  Achievement('l10', 'Ученик', 'Пройди 10 уроков', Icons.school_rounded, C.p, 10, (s) => s.lessons),
  Achievement('l50', 'Знаток', 'Пройди 50 уроков', Icons.auto_stories_rounded, C.pd, 50, (s) => s.lessons),
  Achievement('s3', 'Три дня подряд', 'Занимайся 3 дня подряд', Icons.local_fire_department_rounded, C.flame, 3, (s) => s.bestStreak),
  Achievement('s7', 'Неделя без пропусков', 'Занимайся 7 дней подряд', Icons.local_fire_department_rounded, C.flame, 7, (s) => s.bestStreak),
  Achievement('s30', 'Месяц силы', 'Занимайся 30 дней подряд', Icons.whatshot_rounded, C.red, 30, (s) => s.bestStreak),
  Achievement('p10', 'Снайпер', '10 уроков без единой ошибки', Icons.track_changes_rounded, C.green, 10, (s) => s.perfect),
  Achievement('xp1000', 'Тысяча опыта', 'Набери 1000 опыта', Icons.bolt_rounded, C.gold, 1000, (s) => s.xp),
  Achievement('blitz20', 'Молниеносный', 'Реши 20 примеров в «Молнии»', Icons.flash_on_rounded, C.gold, 20, (s) => s.blitzBest),
  Achievement('fix20', 'Работа над ошибками', 'Исправь 20 ошибок', Icons.healing_rounded, C.green, 20, (s) => s.fixed),
  Achievement('abacus', 'Мастер абакуса', 'Пройди весь курс «Абакус»', Icons.calculate_rounded, C.p, abacusTrack.lessons.length, (s) => _trackDone(abacusTrack)),
  Achievement('mental', 'Мастер счёта', 'Пройди весь курс «Быстрый счёт»', Icons.psychology_rounded, C.pd, mentalTrack.lessons.length, (s) => _trackDone(mentalTrack)),
];

// Achievements earned since the last call (each is announced once).
List<Achievement> newAchievements() {
  final out = [for (final a in achievements) if (a.earned && !save.achSeen.contains(a.id)) a];
  save.achSeen.addAll(out.map((a) => a.id));
  return out;
}

// A badge: coloured when earned, grey with progress when not.
class AchievementBadge extends StatelessWidget {
  final Achievement a;
  const AchievementBadge(this.a, {super.key});
  @override
  Widget build(BuildContext context) {
    final on = a.earned;
    final n = a.now(save).clamp(0, a.goal);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: on ? a.color.withValues(alpha: .1) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? a.color : C.line, width: 2)),
      child: Row(children: [
        Icon(a.icon, color: on ? a.color : C.lockD, size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(a.title, maxLines: 1, style: tx(15, w: FontWeight.w900, color: on ? C.ink : C.mut))),
            Text(on ? a.text : '${a.text} · $n/${a.goal}', maxLines: 2, overflow: TextOverflow.ellipsis, style: tx(12, w: FontWeight.w700, color: C.mut)),
          ]),
        ),
      ]),
    );
  }
}
