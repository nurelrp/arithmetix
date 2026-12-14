// The «Задания» tab: today's quests, practice (Молния, Работа над ошибками, the placement test) and the gem shop.
import 'package:material_ui/material_ui.dart';
import 'avatars.dart';
import 'blitz.dart';
import 'cloud.dart';
import 'i18n.dart';
import 'lesson_screen.dart';
import 'mistakes.dart';
import 'placement.dart';
import 'quests.dart';
import 'save.dart';
import 'sound.dart';
import 'theme.dart';
import 'trainer.dart';

const freezePrice = 50;
const _gemBlue = Color(0xFF3AA0FF);

class TasksTab extends StatefulWidget {
  final VoidCallback onChange;
  const TasksTab({super.key, required this.onChange});
  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  void changed() {
    save.store();
    syncSoon();
    widget.onChange();
    if (mounted) setState(() {});
  }

  Future<void> go(Widget screen) async {
    sfx.tap();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    widget.onChange();
    if (mounted) setState(() {});
  }

  void _msg(String s) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(s, style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.snack, behavior: SnackBarBehavior.floating));
  }

  Widget _title(String s) => Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 10), child: Text(s, style: tx(22, w: FontWeight.w900)));

  @override
  Widget build(BuildContext context) {
    save.tick();
    final due = dueMistakes;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
      Row(children: [
        Expanded(child: Text(tr('Задания дня'), style: tx(26, w: FontWeight.w900))),
        Stat(Icons.diamond_rounded, _gemBlue, '${save.gems}'),
      ]),
      Text(tr('Новые задания каждый день. Выполни — и забери кристаллы.'), style: tx(14, w: FontWeight.w700, color: C.mut)),
      const SizedBox(height: 10),
      for (final id in save.quests) _quest(id),
      _title(tr('Тренировка')),
      _card(
        icon: Icons.flash_on_rounded,
        color: C.gold,
        title: tr('Молния'),
        text: save.blitzBest > 0 ? tr('60 секунд на скорость. Рекорд: {n}', {'n': save.blitzBest}) : tr('60 секунд на скорость. Сколько успеешь?'),
        onTap: () => go(const BlitzScreen()),
      ),
      _card(
        icon: Icons.emoji_events_rounded,
        color: const Color(0xFFFF7A1A),
        title: tr('Турнир выходного дня'),
        text: tourneyOpen ? tr('Идёт сейчас! Одна «Молния» для всех — кто больше?') : tr('Каждую субботу и воскресенье. Посмотри итоги прошлого.'),
        badge: tourneyOpen ? '!' : null,
        onTap: () => go(const TourneyScreen()),
      ),
      _card(
        icon: Icons.bolt_rounded,
        color: const Color(0xFF2F7DF6),
        title: tr('Флеш-анзан'),
        text: tr('Числа мелькают одно за другим. Сам выбери, сколько их и как быстро.'),
        onTap: () => go(const FlashTrainerScreen()),
      ),
      _card(
        icon: Icons.calculate_rounded,
        color: C.wood,
        title: tr('Свободный абакус'),
        text: tr('Просто считай на абакусе — без заданий и без жизней.'),
        onTap: () => go(const FreeAbacusScreen()),
      ),
      _card(
        icon: Icons.healing_rounded,
        color: C.green,
        title: tr('Работа над ошибками'),
        text: due > 0
            ? tr('Примеров на сегодня: {n}', {'n': due})
            : save.mistakes.isEmpty
                ? tr('Ошибок нет. Если ошибёшься в уроке, пример появится здесь.')
                : tr('На сегодня всё. Остальные примеры вернутся позже.'),
        badge: due > 0 ? '$due' : null,
        onTap: due > 0 ? () => go(LessonScreen(lesson: reviewLesson(), mode: LessonMode.review)) : null,
      ),
      _card(
        icon: Icons.quiz_rounded,
        color: C.p,
        title: tr('Тест на уровень'),
        text: tr('Уже умеешь считать? Тест откроет знакомые темы.'),
        onTap: () => go(LessonScreen(lesson: placementLesson(), mode: LessonMode.placement)),
      ),
      _title(tr('Магазин')),
      _freeze(),
      const SizedBox(height: 12),
      Text(tr('Украшения для аватара'), style: tx(17, w: FontWeight.w900)),
      const SizedBox(height: 10),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: .72,
        children: [for (var k = 0; k < accCount; k++) _acc(k)],
      ),
    ]);
  }

  Widget _quest(int id) {
    final q = questList[id];
    final n = q.now(save).clamp(0, q.goal);
    final done = n >= q.goal, taken = save.claimed.contains(id);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: done && !taken ? C.gold : C.line, width: 2)),
      child: Row(children: [
        Icon(q.icon, color: done ? C.gold : C.p, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(q.text, style: tx(16, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: n / q.goal, minHeight: 12, backgroundColor: C.line, color: C.gold))),
              const SizedBox(width: 8),
              Text('$n/${q.goal}', style: tx(13, w: FontWeight.w800, color: C.mut)),
            ]),
          ]),
        ),
        const SizedBox(width: 10),
        if (taken)
          const Icon(Icons.check_circle_rounded, color: C.green, size: 32)
        else if (done)
          Chunky(
            onTap: () {
              final g = claimQuest(id);
              sfx.win();
              _msg(tr('+{n} кристаллов!', {'n': g}));
              changed();
            },
            color: C.gold,
            edge: C.goldD,
            depth: 4,
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(tr('ЗАБРАТЬ'), style: tx(14, w: FontWeight.w900, color: Colors.white)),
          )
        else
          Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.diamond_rounded, color: _gemBlue, size: 20), Text('${q.gems}', style: tx(16, w: FontWeight.w900, color: _gemBlue))]),
      ]),
    );
  }

  Widget _card({required IconData icon, required Color color, required String title, required String text, String? badge, VoidCallback? onTap}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Chunky(
          onTap: onTap,
          color: C.card,
          edge: onTap == null ? C.line : color.withValues(alpha: .5),
          border: onTap == null ? C.line : color,
          depth: 4,
          radius: 18,
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Icon(icon, color: onTap == null ? C.lockD : color, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, textAlign: TextAlign.start, style: tx(18, w: FontWeight.w900, color: C.ink)),
                Text(text, textAlign: TextAlign.start, style: tx(14, w: FontWeight.w700, color: C.mut)),
              ]),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(12)),
                child: Text(badge, style: tx(15, w: FontWeight.w900, color: Colors.white)),
              ),
          ]),
        ),
      );

  Widget _freeze() {
    final full = save.freezes >= maxFreezes;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: C.dark ? const Color(0xFF16283C) : const Color(0xFFE8F4FF), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFB5DBFF), width: 2)),
      child: Row(children: [
        const Icon(Icons.ac_unit_rounded, color: _gemBlue, size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Заморозка серии'), style: tx(17, w: FontWeight.w900)),
            Text(tr('Пропустил день — серия не сгорит. У тебя: {n} из {m}', {'n': save.freezes, 'm': maxFreezes}), style: tx(13, w: FontWeight.w700, color: C.mut)),
          ]),
        ),
        const SizedBox(width: 8),
        _priceButton(freezePrice, enabled: !full, onBuy: () {
          save.gems -= freezePrice;
          save.freezes++;
          _msg(tr('Заморозка куплена!'));
          changed();
        }),
      ]),
    );
  }

  Widget _priceButton(int price, {required bool enabled, required VoidCallback onBuy}) => Chunky(
        onTap: enabled
            ? () {
                if (save.gems < price) {
                  _msg(tr('Не хватает кристаллов. Выполняй задания и проходи уроки!'));
                  return;
                }
                sfx.win();
                onBuy();
              }
            : null,
        color: enabled ? _gemBlue : C.lock,
        edge: enabled ? const Color(0xFF1F7FD6) : C.lockD,
        depth: 4,
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.diamond_rounded, color: Colors.white, size: 16),
            const SizedBox(width: 2),
            Text('$price', style: tx(15, w: FontWeight.w900, color: Colors.white)),
          ]),
        ),
      );

  Widget _acc(int k) {
    final own = save.owned.contains(k), worn = save.acc == k;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: worn ? C.light : C.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: worn ? C.p : C.line, width: 2)),
      child: Column(children: [
        AvatarPic(save.avatar, size: 58, acc: k),
        const SizedBox(height: 4),
        Expanded(child: Center(child: Text(tr(accNames[k]), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: tx(12, w: FontWeight.w800)))),
        if (!own)
          _priceButton(accPrices[k], enabled: true, onBuy: () {
            save.gems -= accPrices[k];
            save.owned.add(k);
            save.acc = k;
            changed();
          })
        else
          GestureDetector(
            onTap: () {
              sfx.tap();
              save.acc = worn ? -1 : k;
              changed();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(worn ? tr('СНЯТЬ') : tr('НАДЕТЬ'), style: tx(13, w: FontWeight.w900, color: worn ? C.mut : C.p)),
            ),
          ),
      ]),
    );
  }
}
