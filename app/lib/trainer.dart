// Free practice: the flash-anzan trainer with its own settings, a free abacus, and the weekend tournament.
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'abacus.dart';
import 'avatars.dart';
import 'blitz.dart';
import 'cloud.dart';
import 'i18n.dart';
import 'karen.dart';
import 'save.dart';
import 'sound.dart';
import 'theme.dart';
import 'voice.dart';

Widget _chip(String label, bool on, VoidCallback tap) => Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Chunky(
        onTap: tap,
        color: on ? C.light : C.card,
        edge: on ? C.p : C.line,
        border: on ? C.p : C.line,
        depth: 3,
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Text(label, style: tx(16, w: FontWeight.w900, color: on ? C.accent : C.ink)),
      ),
    );

Widget _label(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 16, 2, 8), child: Text(t, style: tx(17, w: FontWeight.w900)));

// ---------- flash anzan ----------
/// The numbers of one round: never below zero, so a child can always follow the sum.
List<int> flashNumbers(math.Random r, {required int n, required int digits, required bool minus}) {
  final lo = digits == 1 ? 1 : math.pow(10, digits - 1).toInt(), hi = math.pow(10, digits).toInt() - 1;
  final out = <int>[];
  var sum = 0;
  for (var k = 0; k < n; k++) {
    final x = lo + r.nextInt(hi - lo + 1);
    if (k > 0 && minus && x <= sum && r.nextInt(3) == 0) {
      out.add(-x);
      sum -= x;
    } else {
      out.add(x);
      sum += x;
    }
  }
  return out;
}

class FlashTrainerScreen extends StatefulWidget {
  const FlashTrainerScreen({super.key});
  @override
  State<FlashTrainerScreen> createState() => _FlashTrainerScreenState();
}

enum _FStage { setup, show, answer, result }

class _FlashTrainerScreenState extends State<FlashTrainerScreen> {
  final r = math.Random();
  _FStage stage = _FStage.setup;
  List<int> nums = [];
  int step = 0;
  String input = '';
  bool? right;
  Timer? _t;

  int get sum => nums.fold(0, (a, b) => a + b);

  @override
  void dispose() {
    _t?.cancel();
    stopVoice();
    super.dispose();
  }

  void start() {
    sfx.tap();
    save.store(touch: false);
    nums = flashNumbers(r, n: save.flashN, digits: save.flashDigits, minus: save.flashMinus);
    setState(() {
      stage = _FStage.show;
      step = 0;
      input = '';
      right = null;
    });
    // a short pause so the eyes are ready, then one number per tick
    _t = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      _showStep();
      _t = Timer.periodic(Duration(milliseconds: save.flashMs), (t) {
        if (!mounted) return t.cancel();
        setState(() => step++);
        if (step >= nums.length) {
          t.cancel();
          setState(() => stage = _FStage.answer);
        } else {
          _showStep();
        }
      });
    });
    setState(() => step = -1);
  }

  void _showStep() {
    if (step < 0) setState(() => step = 0);
    sfx.flash();
    sayNumber(nums[step], first: step == 0);
  }

  void type(String k) {
    sfx.tap();
    setState(() {
      if (k == '⌫') {
        if (input.isNotEmpty) input = input.substring(0, input.length - 1);
      } else if (input.length < 6) {
        input += k;
      }
    });
  }

  Future<void> check() async {
    final ok = int.tryParse(input) == sum;
    ok ? sfx.right() : sfx.wrong();
    HapticFeedback.lightImpact();
    if (ok) {
      save.flashRight++;
      save.earn(math.max(2, save.flashN ~/ 2 + save.flashDigits));
    }
    await save.store();
    syncSoon();
    setState(() {
      right = ok;
      stage = _FStage.result;
    });
  }

  String _sign(int k) => k == 0 ? '${nums[0]}' : (nums[k] >= 0 ? '+${nums[k]}' : '−${-nums[k]}');

  @override
  Widget build(BuildContext context) {
    final body = switch (stage) {
      _FStage.setup => ListView(children: [
          Row(children: [
            IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: C.mut, size: 30)),
            Expanded(child: Text(tr('Флеш-анзан'), style: tx(26, w: FontWeight.w900))),
          ]),
          const SizedBox(height: 6),
          KarenSays(tr('Числа появятся по одному. Двигай воображаемые бусины и держи в голове только сумму.'), mood: Mood.think, size: 80),
          _label(tr('Сколько чисел')),
          Wrap(children: [for (final n in const [3, 5, 7, 10, 12, 15]) _chip('$n', save.flashN == n, () => setState(() => save.flashN = n))]),
          _label(tr('Какие числа')),
          Wrap(children: [
            for (final (d, t) in [(1, tr('1–9')), (2, tr('10–99')), (3, tr('100–999'))]) _chip(t, save.flashDigits == d, () => setState(() => save.flashDigits = d)),
          ]),
          _label(tr('Скорость: одно число за')),
          Wrap(children: [
            for (final ms in const [2000, 1500, 1000, 700, 500, 300]) _chip(tr('{s} с', {'s': (ms / 1000).toString().replaceAll('.', lang == Lang.en ? '.' : ',')}), save.flashMs == ms, () => setState(() => save.flashMs = ms)),
          ]),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: save.flashMinus,
            activeThumbColor: C.p,
            title: Text(tr('С вычитанием'), style: tx(17, w: FontWeight.w800)),
            onChanged: (v) => setState(() => save.flashMinus = v),
          ),
          if (save.flashRight > 0) Text(tr('Верно решено: {n}', {'n': save.flashRight}), style: tx(15, w: FontWeight.w800, color: C.mut)),
          const SizedBox(height: 16),
          BigButton(tr('Старт'), onTap: start),
        ]),
      _FStage.show => Column(children: [
          const Spacer(),
          Center(
            child: step < 0 || step >= nums.length
                ? Text('•', style: tx(60, w: FontWeight.w900, color: C.lockD))
                : Text(_sign(step), key: ValueKey(step), style: tx(nums.isNotEmpty && save.flashDigits >= 3 ? 96 : 120, w: FontWeight.w900, color: step.isEven ? C.p : C.accent)),
          ),
          const Spacer(),
          Text(tr('{a} из {b}', {'a': math.max(0, math.min(step + 1, nums.length)), 'b': nums.length}), style: tx(16, w: FontWeight.w800, color: C.mut)),
        ]),
      _FStage.answer || _FStage.result => Column(children: [
          const SizedBox(height: 10),
          Text(stage == _FStage.answer ? tr('Сколько получилось?') : (right! ? tr('Верно!') : tr('Ответ: {n}', {'n': sum})), style: tx(28, w: FontWeight.w900, color: stage == _FStage.answer ? C.ink : (right! ? C.green : C.red))),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: right == null ? C.light : (right! ? C.greenL : C.redL), borderRadius: BorderRadius.circular(18), border: Border.all(color: right == null ? C.p.withValues(alpha: .35) : (right! ? C.green : C.red), width: 2.5)),
            child: Text(input.isEmpty ? '?' : input, style: tx(40, w: FontWeight.w900, color: input.isEmpty ? C.p.withValues(alpha: .35) : C.ink)),
          ),
          if (stage == _FStage.result) ...[
            const SizedBox(height: 14),
            Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [for (var k = 0; k < nums.length; k++) Text(_sign(k), style: tx(20, w: FontWeight.w900, color: C.mut))]),
            Text('= $sum', style: tx(24, w: FontWeight.w900)),
            const Spacer(),
            BigButton(tr('Ещё раз'), onTap: start),
            const SizedBox(height: 8),
            TextButton(onPressed: () => setState(() => stage = _FStage.setup), child: Text(tr('НАСТРОЙКИ'), style: tx(16, w: FontWeight.w900, color: C.p))),
          ] else ...[
            const Spacer(),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['', '0', '⌫'],
            ])
              Row(children: [
                for (final k in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: k.isEmpty
                          ? const SizedBox()
                          : Chunky(
                              onTap: () => type(k),
                              color: C.card,
                              edge: C.line,
                              border: C.line,
                              depth: 4,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: k == '⌫' ? Icon(Icons.backspace_rounded, color: C.mut) : Text(k, style: tx(28, w: FontWeight.w900, color: C.ink)),
                            ),
                    ),
                  ),
              ]),
            const SizedBox(height: 8),
            BigButton(tr('Проверить'), onTap: input.isEmpty ? null : check),
          ],
        ]),
    };
    return Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: body)));
  }
}

// ---------- free abacus ----------
class FreeAbacusScreen extends StatefulWidget {
  const FreeAbacusScreen({super.key});
  @override
  State<FreeAbacusScreen> createState() => _FreeAbacusScreenState();
}

class _FreeAbacusScreenState extends State<FreeAbacusScreen> {
  int rods = 4, value = 0, gen = 0;
  bool show = true;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: C.mut, size: 30)),
                Expanded(child: Text(tr('Свободный абакус'), style: tx(26, w: FontWeight.w900))),
              ]),
              const SizedBox(height: 8),
              Text(tr('Двигай бусины как хочешь: набери число, прибавь, отними — и проверь себя.'), style: tx(15, w: FontWeight.w700, color: C.mut, h: 1.3)),
              const SizedBox(height: 14),
              AnimatedOpacity(
                opacity: show ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: Text('$value', style: tx(56, w: FontWeight.w900, color: C.accent)),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Center(
                  child: Abacus(
                    key: ValueKey('$rods/$gen'),
                    rods: rods,
                    onChanged: (v) {
                      sfx.bead();
                      setState(() => value = v);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Text(tr('Стержней:'), style: tx(16, w: FontWeight.w800)),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(children: [
                    for (final n in const [1, 2, 3, 4, 5, 6])
                      _chip('$n', rods == n, () => setState(() {
                            rods = n;
                            value = 0;
                          })),
                  ]),
                ),
              ]),
              Row(children: [
                Expanded(
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: show,
                    activeThumbColor: C.p,
                    title: Text(tr('Показывать число'), style: tx(16, w: FontWeight.w800)),
                    onChanged: (v) => setState(() => show = v),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    gen++;
                    value = 0;
                  }),
                  icon: const Icon(Icons.restart_alt_rounded, color: C.p),
                  label: Text(tr('СБРОСИТЬ'), style: tx(15, w: FontWeight.w900, color: C.p)),
                ),
              ]),
            ]),
          ),
        ),
      );
}

// ---------- weekend tournament ----------
/// Saturday and Sunday in Bishkek: everyone plays «Молния» with the same examples of the week.
bool get tourneyOpen => bishkekNow().weekday >= DateTime.saturday;
int tourneySeed(String week) => int.parse(week.replaceAll('-', ''));
String _lastWeek() => dayKey(DateTime.parse(weekKey()).subtract(const Duration(days: 7)));

class TourneyRow {
  final String id, name;
  final int score, avatar;
  TourneyRow(this.id, this.name, this.score, this.avatar);
}

Future<List<TourneyRow>> tourneyTable(String week) async {
  final r = await api('GET', 'arx_tourney?select=user_id,score,arx_profiles(name,avatar)&week=eq.$week&order=score.desc&limit=50');
  return [
    for (final x in jsonOf(r) as List)
      TourneyRow('${x['user_id']}', '${(x['arx_profiles'] as Map?)?['name'] ?? '?'}', (x['score'] as num).toInt(), ((x['arx_profiles'] as Map?)?['avatar'] as num?)?.toInt() ?? 0),
  ];
}

class TourneyScreen extends StatefulWidget {
  const TourneyScreen({super.key});
  @override
  State<TourneyScreen> createState() => _TourneyScreenState();
}

class _TourneyScreenState extends State<TourneyScreen> {
  Future<List<TourneyRow>>? rows;
  String? sendError;

  String get week => tourneyOpen ? weekKey() : _lastWeek();

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() => setState(() => rows = tourneyTable(week));

  Future<void> submit(int score) async {
    try {
      await api('POST', 'rpc/arx_tourney_score', body: {'score': score});
      sendError = null;
    } on CloudError catch (e) {
      sendError = '$e';
    } catch (_) {
      sendError = tr('Нет связи. Проверь интернет и попробуй ещё раз');
    }
  }

  Future<void> play() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => BlitzScreen(seed: tourneySeed(weekKey()), onDone: submit)));
    if (!mounted) return;
    if (sendError != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(sendError!, style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.snack, behavior: SnackBarBehavior.floating));
    }
    load();
  }

  @override
  Widget build(BuildContext context) {
    final open = tourneyOpen;
    final daysLeft = DateTime.saturday - bishkekNow().weekday;
    return Scaffold(
      appBar: AppBar(backgroundColor: C.bg, surfaceTintColor: C.bg, title: Text(tr('Турнир выходного дня'), style: tx(22, w: FontWeight.w900)), leading: IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink))),
      body: SafeArea(
        child: RefreshIndicator(
          color: C.p,
          onRefresh: () async => load(),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
            KarenSays(
                open
                    ? tr('Турнир идёт! Одна и та же «Молния» для всех: 60 секунд, примеры одинаковые. В таблицу попадает твой лучший результат.')
                    : tr('Турнир проходит в субботу и воскресенье. До начала: {n} {d}. Ниже — итоги прошлого турнира.', {'n': daysLeft, 'd': daysWord(daysLeft)}),
                mood: open ? Mood.cheer : Mood.think,
                size: 80),
            const SizedBox(height: 14),
            if (open) BigButton(save.signedIn ? tr('Играть') : tr('Войди в аккаунт, чтобы играть'), color: C.gold, edge: C.goldD, onTap: save.signedIn ? play : null),
            Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 8), child: Text(open ? tr('Таблица турнира') : tr('Итоги прошлого турнира'), style: tx(20, w: FontWeight.w900))),
            FutureBuilder<List<TourneyRow>>(
              future: rows,
              builder: (_, s) {
                if (s.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: C.p)));
                if (s.hasError) return Text(s.error is CloudError ? '${s.error}' : tr('Нет связи. Проверь интернет и попробуй ещё раз'), style: tx(15, w: FontWeight.w800, color: C.mut));
                final l = s.data!;
                if (l.isEmpty) return Text(open ? tr('Пока никто не сыграл. Будь первым!') : tr('В прошлом турнире никто не играл.'), style: tx(15, w: FontWeight.w800, color: C.mut));
                return Column(children: [
                  for (var k = 0; k < l.length; k++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(color: l[k].id == save.userId ? C.light : C.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: l[k].id == save.userId ? C.p : C.line, width: 2)),
                      child: Row(children: [
                        SizedBox(width: 34, child: k < 3 ? Icon(Icons.workspace_premium_rounded, color: [C.gold, const Color(0xFFB8C2CC), const Color(0xFFD08A4E)][k], size: 28) : Text('${k + 1}', textAlign: TextAlign.center, style: tx(17, w: FontWeight.w900, color: C.mut))),
                        const SizedBox(width: 8),
                        AvatarPic(l[k].avatar, size: 36),
                        const SizedBox(width: 10),
                        Expanded(child: Text(l[k].name, overflow: TextOverflow.ellipsis, style: tx(17, w: FontWeight.w800))),
                        const Icon(Icons.flash_on_rounded, color: C.gold, size: 22),
                        Text('${l[k].score}', style: tx(18, w: FontWeight.w900)),
                      ]),
                    ),
                ]);
              },
            ),
          ]),
        ),
      ),
    );
  }
}
