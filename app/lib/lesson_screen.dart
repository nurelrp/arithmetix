// A lesson: exercises one by one, «Проверить» → feedback with Karen → «Продолжить».
// A wrong exercise costs a heart and comes back at the end, so a lesson ends only when everything is solved.
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'abacus.dart';
import 'cloud.dart';
import 'course.dart';
import 'i18n.dart';
import 'karen.dart';
import 'mistakes.dart';
import 'placement.dart';
import 'quests.dart';
import 'save.dart';
import 'sound.dart';
import 'theme.dart';
import 'voice.dart';

List<String> get _praise => [for (final p in [tr('Отлично!'), tr('Верно!'), tr('Супер!'), tr('Так держать!'), tr('Молодец!'), tr('Точно в цель!'), tr('Здорово!')]) tr(p)];

// course: a lesson of the course · review: «Работа над ошибками» · placement: the placement test
enum LessonMode { course, review, placement }

class LessonScreen extends StatefulWidget {
  final Lesson lesson;
  final LessonMode mode;
  const LessonScreen({super.key, required this.lesson, this.mode = LessonMode.course});
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  late final List<Ex> queue = widget.lesson.make(math.Random());
  late final int total = queue.where((e) => e.graded).length;
  int i = 0, solved = 0, mistakes = 0;
  final tried = Set<Ex>.identity(); // exercises answered at least once (a review counts the first try)
  final results = <String, bool>{}; // placement: unit tag → right
  LessonMode get mode => widget.mode;
  bool get usesHearts => mode == LessonMode.course;
  bool? right; // null: not checked yet
  String input = '';
  int abacus = 0;
  int? picked;
  int abacusKey = 0;
  final started = DateTime.now();
  // flash
  int flashStep = -1; // -1 ready, 0..n-1 showing, n done
  Timer? _flash;

  Ex get ex => queue[i];

  @override
  void dispose() {
    _flash?.cancel();
    stopVoice();
    super.dispose();
  }

  bool get canCheck => switch (ex.kind) {
        ExKind.teach => true,
        ExKind.setAbacus || ExKind.calcAbacus => true,
        ExKind.readAbacus || ExKind.choice => picked != null,
        ExKind.mental => input.isNotEmpty,
        ExKind.flash => flashStep >= ex.numbers.length && input.isNotEmpty,
      };

  int? get given => switch (ex.kind) {
        ExKind.setAbacus || ExKind.calcAbacus => abacus,
        ExKind.readAbacus || ExKind.choice => picked == null ? null : ex.options[picked!],
        ExKind.mental || ExKind.flash => int.tryParse(input),
        ExKind.teach => null,
      };

  void check({bool giveUp = false}) {
    if (ex.kind == ExKind.teach) return next();
    final ok = !giveUp && given == ex.answer;
    final first = tried.add(ex);
    setState(() => right = ok);
    if (ok) {
      solved++;
      sfx.right();
      HapticFeedback.lightImpact();
    } else {
      mistakes++;
      sfx.wrong();
      HapticFeedback.mediumImpact();
    }
    switch (mode) {
      case LessonMode.course:
        if (!ok) {
          save.loseHeart();
          addMistake(ex);
          save.store();
          queue.add(ex); // try again at the end
        }
      case LessonMode.review:
        if (first) reviewed(ex, right: ok);
        if (!ok) queue.add(ex);
        save.store();
      case LessonMode.placement:
        results[ex.tag] = ok;
        // a miss ends this track's part of the test: the next units are harder
        if (!ok) {
          final t = placementTrack(ex);
          for (var k = queue.length - 1; k > i; k--) {
            if (placementTrack(queue[k]) == t) queue.removeAt(k);
          }
        }
    }
  }

  void next() {
    if (usesHearts && save.hearts <= 0) {
      _outOfHearts();
      return;
    }
    if (i + 1 >= queue.length) {
      _finish();
      return;
    }
    setState(() {
      i++;
      right = null;
      input = '';
      abacus = 0;
      picked = null;
      abacusKey++;
      flashStep = -1;
    });
  }

  void startFlash() {
    sfx.tap();
    setState(() => flashStep = 0);
    sfx.flash();
    sayNumber(ex.numbers[0], first: true);
    _flash = Timer.periodic(Duration(milliseconds: (ex.interval * 1000).round()), (t) {
      if (!mounted) return t.cancel();
      setState(() => flashStep++);
      if (flashStep >= ex.numbers.length) {
        t.cancel();
      } else {
        sfx.flash();
        sayNumber(ex.numbers[flashStep], first: false);
      }
    });
  }

  Future<void> _finish() async {
    if (mode == LessonMode.placement) {
      final opened = applyPlacement(results);
      await save.store();
      syncSoon();
      sfx.win();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PlacementResult(opened: opened)));
      return;
    }
    final flawless = mistakes == 0;
    final xp = 10 + (flawless ? 5 : 0);
    final extended = mode == LessonMode.review ? save.earn(xp, gotGems: 5) : save.finish(widget.lesson.id, xp, flawless: flawless);
    final got = newAchievements();
    await save.store();
    syncSoon();
    sfx.win();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ResultScreen(
            xp: xp,
            accuracy: total == 0 ? 100 : (100 * total / (total + mistakes)).round(),
            time: DateTime.now().difference(started),
            streakUp: extended,
            title: mode == LessonMode.review ? tr('Ошибки разобраны!') : null,
            achievements: got)));
  }

  void _outOfHearts() {
    sfx.lose();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Karen(size: 120, mood: Mood.sad),
            const SizedBox(height: 12),
            Text(tr('Жизни закончились'), style: tx(24, w: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(tr('Новая жизнь появится через {n} минут. Отдохни немного — и продолжим!', {'n': heartMinutes}), textAlign: TextAlign.center, style: tx(16, w: FontWeight.w700, color: C.mut, h: 1.35)),
            const SizedBox(height: 18),
            if (save.gems >= 50)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BigButton(tr('Восстановить за 50 ◆'), color: C.gold, edge: C.goldD, onTap: () {
                  save.gems -= 50;
                  save.hearts = maxHearts;
                  save.heartsAt = 0;
                  save.store();
                  Navigator.pop(c);
                  next();
                }),
              ),
            BigButton(tr('Выйти'), onTap: () {
              Navigator.pop(c);
              Navigator.pop(context);
            }),
          ]),
        ),
      ),
    );
  }

  Future<bool> _confirmQuit() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Karen(size: 110, mood: Mood.sad),
            const SizedBox(height: 10),
            Text(tr('Уже уходишь?'), style: tx(24, w: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(tr('Прогресс этого урока не сохранится.'), textAlign: TextAlign.center, style: tx(16, w: FontWeight.w700, color: C.mut)),
            const SizedBox(height: 18),
            BigButton(tr('Продолжить урок'), onTap: () => Navigator.pop(c, false)),
            const SizedBox(height: 10),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('ВЫЙТИ'), style: tx(16, w: FontWeight.w900, color: C.red))),
          ]),
        ),
      ),
    );
    return r ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final progress = mode == LessonMode.placement ? i / queue.length : total == 0 ? 0.0 : solved / total;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        if (await _confirmQuit() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 18, 6),
              child: Row(children: [
                IconButton(
                    onPressed: () async {
                      if (await _confirmQuit() && context.mounted) Navigator.pop(context);
                    },
                    icon: Icon(Icons.close_rounded, color: C.mut, size: 30)),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: progress),
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 16, backgroundColor: C.line, color: C.p),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                if (usesHearts) Stat(Icons.favorite_rounded, C.red, '${save.hearts}'),
              ]),
            ),
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 8, 22, 16), child: _body())),
            _bottom(),
          ]),
        ),
      ),
    );
  }

  Widget _label(String s) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(s.toUpperCase(), style: tx(14, w: FontWeight.w900, color: C.p, ls: .8)));
  Widget _q(String s, {double size = 26}) => Text(s, style: tx(size, w: FontWeight.w900, h: 1.2));

  Widget _body() {
    final e = ex;
    final locked = right != null;
    switch (e.kind) {
      case ExKind.teach:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(tr('Новое правило')),
          _q(e.title, size: 28),
          const SizedBox(height: 16),
          KarenSays(e.text, mood: Mood.wave, size: 104),
          if (e.value > 0) ...[const SizedBox(height: 22), Center(child: SizedBox(height: 230, child: Abacus(rods: e.rods, value: e.value, readOnly: true, showDigits: true)))],
        ]);
      case ExKind.setAbacus || ExKind.calcAbacus:
        final calc = e.kind == ExKind.calcAbacus;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(calc ? tr('Посчитай на абакусе') : tr('Абакус')),
          _q(calc ? e.prompt : e.prompt, size: calc ? 34 : 26),
          if (i < 2 || calc && i < 3) Padding(padding: const EdgeInsets.only(top: 14), child: KarenSays(widget.lesson.tip, size: 70, mood: Mood.think)),
          const SizedBox(height: 22),
          Center(
            child: SizedBox(
              height: 250,
              child: IgnorePointer(
                ignoring: locked,
                child: Abacus(
                    key: ValueKey(abacusKey),
                    rods: math.max(e.rods, '${e.answer}'.length),
                    showDigits: e.showDigits,
                    onChanged: (v) {
                      sfx.bead();
                      setState(() => abacus = v);
                    }),
              ),
            ),
          ),
          if (!locked)
            Center(
                child: TextButton.icon(
                    onPressed: () => setState(() {
                          abacusKey++;
                          abacus = 0;
                        }),
                    icon: Icon(Icons.refresh_rounded, color: C.mut),
                    label: Text(tr('Сбросить'), style: tx(16, w: FontWeight.w800, color: C.mut)))),
        ]);
      case ExKind.readAbacus:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(tr('Прочитай абакус')),
          _q(e.prompt),
          const SizedBox(height: 20),
          Center(child: SizedBox(height: 210, child: Abacus(rods: e.rods, value: e.value, readOnly: true))),
          const SizedBox(height: 20),
          _options(e, locked),
        ]);
      case ExKind.choice:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(tr('Выбери ответ')),
          const SizedBox(height: 10),
          Center(child: _q(e.prompt, size: 40)),
          const SizedBox(height: 26),
          _options(e, locked),
        ]);
      case ExKind.mental:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(tr('Посчитай в уме')),
          const SizedBox(height: 10),
          Center(child: _q(e.prompt, size: 40)),
          const SizedBox(height: 18),
          _answerBox(),
          const SizedBox(height: 14),
          if (!locked) _keypad(),
        ]);
      case ExKind.flash:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(tr('Флеш-счёт')),
          _q(flashStep < 0 ? tr('Числа появятся по одному. Сложи их в уме') : flashStep < e.numbers.length ? tr('Считай…') : tr('Сколько получилось?'), size: 24),
          const SizedBox(height: 20),
          SizedBox(
            height: 190,
            child: Center(
              child: flashStep < 0
                  ? Chunky(onTap: startFlash, color: C.gold, edge: C.goldD, padding: EdgeInsets.symmetric(horizontal: 36, vertical: 18), child: Text(tr('НАЧАТЬ')))
                  : flashStep < e.numbers.length
                      ? TweenAnimationBuilder<double>(
                          key: ValueKey(flashStep),
                          tween: Tween(begin: .5, end: 1),
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          builder: (_, s, child) => Transform.scale(scale: s, child: child),
                          child: Text(
                            flashStep == 0 ? '${e.numbers[0]}' : (e.numbers[flashStep] >= 0 ? '+${e.numbers[flashStep]}' : '−${-e.numbers[flashStep]}'),
                            style: tx(110, w: FontWeight.w900, color: C.p),
                          ),
                        )
                      : const Karen(size: 120, mood: Mood.think),
            ),
          ),
          if (flashStep >= e.numbers.length) ...[_answerBox(), const SizedBox(height: 14), if (!locked) _keypad()],
        ]);
    }
  }

  Widget _options(Ex e, bool locked) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 2.2,
        children: [
          for (var k = 0; k < e.options.length; k++)
            Chunky(
              onTap: locked ? null : () => setState(() => picked = k),
              color: picked == k ? C.light : C.card,
              edge: picked == k ? C.p : C.line,
              border: picked == k ? C.p : C.line,
              depth: 4,
              child: Text('${e.options[k]}', style: tx(28, w: FontWeight.w900, color: picked == k ? C.accent : C.ink)),
            ),
        ],
      );

  Widget _answerBox() => Container(
        width: double.infinity,
        height: 76,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: C.light, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.p.withValues(alpha: .35), width: 2.5)),
        child: Text(input.isEmpty ? '?' : input, style: tx(40, w: FontWeight.w900, color: input.isEmpty ? C.p.withValues(alpha: .35) : C.ink)),
      );

  Widget _keypad() {
    Widget key(String k) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Chunky(
              onTap: () {
                sfx.tap();
                setState(() {
                  if (k == '⌫') {
                    if (input.isNotEmpty) input = input.substring(0, input.length - 1);
                  } else if (k == '−') {
                    input = input.startsWith('-') ? input.substring(1) : '-$input';
                  } else if (input.replaceAll('-', '').length < 7) {
                    input = input == '0' ? k : input + k;
                  }
                });
              },
              color: C.card,
              edge: C.line,
              border: C.line,
              depth: 4,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: k == '⌫' ? Icon(Icons.backspace_rounded, color: C.mut) : Text(k, style: tx(28, w: FontWeight.w900, color: C.ink)),
            ),
          ),
        );
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['−', '0', '⌫'],
    ];
    return Column(children: [for (final r in rows) Row(children: [for (final k in r) key(k)])]);
  }

  Widget _bottom() {
    final r = right;
    if (r == null) {
      final teach = ex.kind == ExKind.teach;
      final flashWait = ex.kind == ExKind.flash && flashStep < ex.numbers.length;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          BigButton(teach ? tr('Понятно') : tr('Проверить'), onTap: flashWait || !canCheck ? null : check),
          // in the test a guess would open lessons that are too hard
          if (mode == LessonMode.placement && !flashWait)
            TextButton(onPressed: () => check(giveUp: true), child: Text(tr('НЕ ЗНАЮ'), style: tx(15, w: FontWeight.w900, color: C.mut))),
        ]),
      );
    }
    final ans = ex.answer;
    final tip = widget.lesson.tip;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      color: r ? C.greenL : C.redL,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Karen(size: 64, mood: r ? Mood.happy : Mood.sad),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r ? _praise[(i + solved) % _praise.length] : tr('Правильный ответ: {a}', {'a': ans}), style: tx(22, w: FontWeight.w900, color: r ? C.greenD : C.redD)),
              if (!r && mode != LessonMode.placement) Text(tip, style: tx(15, w: FontWeight.w700, color: C.redD, h: 1.3)),
              if (!r && mode != LessonMode.placement) Text(tr('Этот пример вернётся в конце урока.'), style: tx(13, w: FontWeight.w700, color: C.redD.withValues(alpha: .75))),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        BigButton(tr('Продолжить'), color: r ? C.green : C.red, edge: r ? C.greenD : C.redD, onTap: next),
      ]),
    );
  }
}

class ResultScreen extends StatelessWidget {
  final int xp, accuracy;
  final Duration time;
  final bool streakUp;
  final String? title;
  final List<Achievement> achievements;
  const ResultScreen({super.key, required this.xp, required this.accuracy, required this.time, required this.streakUp, this.title, this.achievements = const []});

  @override
  Widget build(BuildContext context) {
    final m = time.inMinutes, s = time.inSeconds % 60;
    Widget card(String title, String value, Color c, IconData icon) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(18)),
            padding: const EdgeInsets.all(3),
            child: Column(children: [
              Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: FittedBox(fit: BoxFit.scaleDown, child: Text(title.toUpperCase(), style: tx(12, w: FontWeight.w900, color: Colors.white, ls: .6)))),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(15)),
                child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: c, size: 22), const SizedBox(width: 4), Text(value, style: tx(22, w: FontWeight.w900, color: c))])),
              ),
            ]),
          ),
        );
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            const Spacer(),
            const Karen(size: 190, mood: Mood.cheer),
            const SizedBox(height: 18),
            Text(title ?? tr('Урок пройден!'), textAlign: TextAlign.center, style: tx(34, w: FontWeight.w900, color: C.gold)),
            const SizedBox(height: 6),
            Text(accuracy == 100 ? tr('Без единой ошибки. Карэн гордится тобой!') : tr('Ошибки — это часть учёбы. Ты справился!'), textAlign: TextAlign.center, style: tx(17, w: FontWeight.w700, color: C.mut)),
            const SizedBox(height: 26),
            Row(children: [
              card(tr('Опыт'), '+$xp', C.gold, Icons.bolt_rounded),
              card(tr('Точность'), '$accuracy%', C.green, Icons.track_changes_rounded),
              card(tr('Время'), '$m:${s.toString().padLeft(2, '0')}', C.p, Icons.timer_rounded),
            ]),
            if (streakUp) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(color: C.dark ? const Color(0xFF3A2A1C) : const Color(0xFFFFF1E5), borderRadius: BorderRadius.circular(16)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.local_fire_department_rounded, color: C.flame, size: 30),
                  const SizedBox(width: 8),
                  Flexible(child: Text(tr('Серия: {n} {d} подряд!', {'n': save.streak, 'd': daysWord(save.streak)}), style: tx(18, w: FontWeight.w900, color: C.flame))),
                ]),
              ),
            ],
            for (final a in achievements) ...[const SizedBox(height: 12), NewAchievement(a)],
            const Spacer(),
            BigButton(tr('Продолжить'), onTap: () => Navigator.pop(context)),
          ]),
        ),
      ),
    );
  }
}

// «Новое достижение» banner on result screens.
class NewAchievement extends StatelessWidget {
  final Achievement a;
  const NewAchievement(this.a, {super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: .6, end: 1),
        duration: const Duration(milliseconds: 500),
        curve: Curves.elasticOut,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: a.color.withValues(alpha: .12), borderRadius: BorderRadius.circular(16), border: Border.all(color: a.color, width: 2)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(a.icon, color: a.color, size: 30),
            const SizedBox(width: 10),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Новое достижение!'), style: tx(12, w: FontWeight.w900, color: a.color)),
                Text(a.title, style: tx(17, w: FontWeight.w900)),
              ]),
            ),
          ]),
        ),
      );
}

class PlacementResult extends StatelessWidget {
  final int opened;
  const PlacementResult({super.key, required this.opened});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(children: [
              const Spacer(),
              Karen(size: 190, mood: opened > 0 ? Mood.cheer : Mood.happy),
              const SizedBox(height: 18),
              Text(tr('Тест пройден!'), style: tx(34, w: FontWeight.w900, color: C.gold)),
              const SizedBox(height: 10),
              Text(
                  opened > 0
                      ? tr('Ты уже многое знаешь! Открыто уроков: {n}. Продолжай с первой незнакомой темы.', {'n': opened})
                      : tr('Начнём с самого начала — так ты ничего не пропустишь.'),
                  textAlign: TextAlign.center,
                  style: tx(18, w: FontWeight.w700, color: C.mut, h: 1.35)),
              const Spacer(),
              BigButton(tr('Продолжить'), onTap: () => Navigator.pop(context)),
            ]),
          ),
        ),
      );
}

