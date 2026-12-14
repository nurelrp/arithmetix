// «Молния»: 60 seconds, as many examples as you can. Examples get harder as the score grows;
// a right answer moves on by itself, a wrong one shakes and clears. No hearts are lost here.
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'cloud.dart';
import 'i18n.dart';
import 'karen.dart';
import 'lesson_screen.dart' show NewAchievement;
import 'quests.dart';
import 'save.dart';
import 'sound.dart';
import 'theme.dart';

const blitzSeconds = 60;

// An example for the current score: addition first, then subtraction, the table, two-digit numbers, division.
(String, int) blitzExample(math.Random r, int score) {
  int n(int lo, int hi) => lo + r.nextInt(hi - lo + 1);
  final level = score ~/ 5;
  switch (level) {
    case 0:
      final a = n(1, 9), b = n(1, 9);
      return ('$a + $b', a + b);
    case 1:
      final a = n(11, 49), b = n(2, 9);
      return r.nextBool() ? ('$a + $b', a + b) : ('$a − $b', a - b);
    case 2:
      final a = n(2, 9), b = n(2, 9);
      return ('$a × $b', a * b);
    case 3:
      final a = n(12, 59), b = n(11, 39);
      return r.nextBool() ? ('$a + $b', a + b) : ('${a + b} − $b', a);
    default:
      final b = n(2, 9), c = n(2, 9), a = n(21, 79), d = n(11, 19);
      return switch (r.nextInt(3)) { 0 => ('${b * c} ÷ $b', c), 1 => ('$b × $c', b * c), _ => ('$a + $d', a + d) };
  }
}

class BlitzScreen extends StatefulWidget {
  final int? seed; // the weekend tournament: the same examples for everyone
  final Future<void> Function(int score)? onDone; // and the score is sent there
  const BlitzScreen({super.key, this.seed, this.onDone});
  @override
  State<BlitzScreen> createState() => _BlitzScreenState();
}

class _BlitzScreenState extends State<BlitzScreen> {
  late final r = math.Random(widget.seed);
  int left = blitzSeconds, score = 0, misses = 0;
  bool started = false, over = false, wrong = false;
  String input = '';
  late (String, int) q = _next();
  Timer? _timer;

  (String, int) _next() => blitzExample(r, score);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void start() {
    sfx.tap();
    setState(() => started = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => left--);
      if (left <= 0) {
        t.cancel();
        _end();
      }
    });
  }

  void type(String k) {
    if (over) return;
    sfx.tap();
    setState(() {
      wrong = false;
      if (k == '⌫') {
        if (input.isNotEmpty) input = input.substring(0, input.length - 1);
        return;
      }
      if (input.length >= 4) return;
      input += k;
    });
    final want = '${q.$2}';
    if (input == want) {
      sfx.right();
      HapticFeedback.lightImpact();
      setState(() {
        score++;
        input = '';
        q = _next();
      });
    } else if (input.length >= want.length) {
      sfx.wrong();
      HapticFeedback.mediumImpact();
      setState(() {
        misses++;
        wrong = true;
        input = '';
      });
    }
  }

  void skip() {
    setState(() {
      misses++;
      input = '';
      q = _next();
    });
  }

  List<Achievement> got = [];
  bool record = false;

  Future<void> _end() async {
    record = score > save.blitzBest;
    if (record) save.blitzBest = score;
    save.blitzGames++;
    save.qBlitz++;
    if (score > save.qBlitzBest) save.qBlitzBest = score;
    if (score > 0) save.earn(score, gotGems: record ? 5 : 0);
    got = newAchievements();
    await save.store();
    await widget.onDone?.call(score);
    syncSoon();
    sfx.win();
    if (mounted) setState(() => over = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: over ? _result() : started ? _game() : _intro())),
    );
  }

  Widget _intro() => Column(children: [
        Align(alignment: Alignment.centerLeft, child: IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: C.mut, size: 30))),
        const Spacer(),
        const Icon(Icons.flash_on_rounded, color: C.gold, size: 90),
        Text(tr('Молния'), style: tx(36, w: FontWeight.w900)),
        const SizedBox(height: 10),
        Text(tr('60 секунд. Реши как можно больше примеров — с каждым правильным ответом они становятся сложнее.'), textAlign: TextAlign.center, style: tx(18, w: FontWeight.w700, color: C.mut, h: 1.35)),
        const SizedBox(height: 16),
        if (save.blitzBest > 0) Text(tr('Твой рекорд: {n}', {'n': save.blitzBest}), style: tx(20, w: FontWeight.w900, color: C.gold)),
        const Spacer(),
        BigButton(tr('Старт'), color: C.gold, edge: C.goldD, onTap: start),
      ]);

  Widget _game() => Column(children: [
        Row(children: [
          IconButton(
              onPressed: () {
                _timer?.cancel();
                Navigator.pop(context);
              },
              icon: Icon(Icons.close_rounded, color: C.mut, size: 30)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(value: left / blitzSeconds, minHeight: 16, backgroundColor: C.line, color: left <= 10 ? C.red : C.gold),
            ),
          ),
          const SizedBox(width: 12),
          Text('$left', style: tx(24, w: FontWeight.w900, color: left <= 10 ? C.red : C.ink)),
        ]),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.flash_on_rounded, color: C.gold, size: 30),
          Text('$score', key: const ValueKey('blitz-score'), style: tx(30, w: FontWeight.w900, color: C.gold)),
        ]),
        const Spacer(),
        Text('${q.$1} =', style: tx(46, w: FontWeight.w900)),
        const SizedBox(height: 14),
        TweenAnimationBuilder<double>(
          key: ValueKey('$misses'),
          tween: Tween(begin: wrong ? 1 : 0, end: 0),
          duration: const Duration(milliseconds: 350),
          builder: (_, v, child) => Transform.translate(offset: Offset(math.sin(v * 18) * 14 * v, 0), child: child),
          child: Container(
            width: double.infinity,
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: wrong ? C.redL : C.light, borderRadius: BorderRadius.circular(18), border: Border.all(color: wrong ? C.red : C.p.withValues(alpha: .35), width: 2.5)),
            child: Text(input.isEmpty ? '?' : input, style: tx(40, w: FontWeight.w900, color: input.isEmpty ? C.p.withValues(alpha: .35) : C.ink)),
          ),
        ),
        const Spacer(),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['»', '0', '⌫'],
        ])
          Row(children: [
            for (final k in row)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Chunky(
                    onTap: () => k == '»' ? skip() : type(k),
                    color: C.card,
                    edge: C.line,
                    border: C.line,
                    depth: 4,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: k == '⌫'
                        ? Icon(Icons.backspace_rounded, color: C.mut)
                        : k == '»'
                            ? Icon(Icons.skip_next_rounded, color: C.mut)
                            : Text(k, style: tx(28, w: FontWeight.w900, color: C.ink)),
                  ),
                ),
              ),
          ]),
      ]);

  Widget _result() => Column(children: [
        const Spacer(),
        Karen(size: 170, mood: record ? Mood.cheer : Mood.happy),
        const SizedBox(height: 14),
        Text(record ? tr('Новый рекорд!') : tr('Время вышло!'), style: tx(32, w: FontWeight.w900, color: C.gold)),
        const SizedBox(height: 8),
        Text(tr('Решено примеров: {n}', {'n': score}), style: tx(22, w: FontWeight.w900)),
        Text(tr('Рекорд: {n} · +{xp} опыта', {'n': save.blitzBest, 'xp': score}), style: tx(16, w: FontWeight.w700, color: C.mut)),
        for (final a in got) ...[const SizedBox(height: 12), NewAchievement(a)],
        const Spacer(),
        BigButton(tr('Ещё раз'), color: C.gold, edge: C.goldD, onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => BlitzScreen(seed: widget.seed, onDone: widget.onDone)))),
        const SizedBox(height: 10),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('ГОТОВО'), style: tx(16, w: FontWeight.w900, color: C.p))),
      ]);
}
