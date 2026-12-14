// Playing together: league tiers, friends and duels, teacher classes with homework, and the report for parents.
// Tables, rules and the weekly tier job are in supabase/social.sql; until it is run these screens say so politely.
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'avatars.dart';
import 'blitz.dart' show blitzExample;
import 'cloud.dart';
import 'course.dart';
import 'i18n.dart';
import 'karen.dart';
import 'lesson_screen.dart';
import 'mistakes.dart' show mistakeFromJson;
import 'save.dart';
import 'sound.dart';
import 'theme.dart';

// ---------- league tiers ----------
const tierRu = ['Бронзовая лига', 'Серебряная лига', 'Золотая лига', 'Сапфировая лига', 'Алмазная лига'];
const tierColors = [Color(0xFFD08A4E), Color(0xFF9AA6B2), C.gold, Color(0xFF2F7DF6), Color(0xFF19B5C9)];
String tierName(int t) => tr(tierRu[t.clamp(0, 4)]);

/// Reads this player's tier and friend code. Leaves tier at -1 while supabase/social.sql is not run yet.
Future<void> loadMe() async {
  if (!save.signedIn) return;
  try {
    final r = await api('GET', 'arx_profiles?select=tier,code&id=eq.${save.userId}');
    final rows = jsonOf(r) as List;
    if (rows.isEmpty) return;
    final m = rows.first as Map;
    save.tier = (m['tier'] as num?)?.toInt() ?? 0;
    save.code = '${m['code'] ?? ''}';
    await save.store(touch: false);
  } on NotReady {
    save.tier = -1;
  }
}

/// How many players of a tier of [n] go up and down on Monday (the same rule as arx_close_week).
(int, int) moves(int n, int tier) => (tier >= 4 ? 0 : math.min(3, (n / 3).ceil()), tier <= 0 || n < 5 ? 0 : math.min(3, (n / 3).floor()));

class TierBadge extends StatelessWidget {
  final int tier;
  final double size;
  const TierBadge(this.tier, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: tierColors[tier.clamp(0, 4)], shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3), boxShadow: [BoxShadow(color: tierColors[tier.clamp(0, 4)].withValues(alpha: .4), blurRadius: 8)]),
        child: Icon(Icons.shield_rounded, color: Colors.white, size: size * .56),
      );
}

// ---------- shared bits ----------
class Profile {
  final String id, name;
  final int weekXp, avatar, streak;
  Profile(this.id, this.name, this.weekXp, this.avatar, this.streak);
}

Future<Map<String, Profile>> profiles(Iterable<String> ids) async {
  final list = ids.toSet().toList();
  if (list.isEmpty) return {};
  final r = await api('GET', 'arx_profiles?select=id,name,week,week_xp,avatar,streak&id=in.(${list.join(',')})');
  save.tick();
  return {
    for (final x in jsonOf(r) as List)
      '${x['id']}': Profile('${x['id']}', '${x['name']}', x['week'] == save.week ? (x['week_xp'] as num).toInt() : 0, (x['avatar'] as num?)?.toInt() ?? 0, (x['streak'] as num?)?.toInt() ?? 0),
  };
}

Widget _card({required Widget child, Color? color, Color? border}) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color ?? C.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: border ?? C.line, width: 2)),
      child: child,
    );

Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 8), child: Text(t, style: tx(20, w: FontWeight.w900)));

Widget _small(String text, {required VoidCallback? onTap, Color color = C.p, Color edge = C.pd}) => Chunky(
      onTap: onTap,
      color: color,
      edge: edge,
      depth: 3,
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(text.toUpperCase(), style: tx(13, w: FontWeight.w900, color: Colors.white)),
    );

InputDecoration _field(String hint) => InputDecoration(hintText: hint, counterText: '', filled: true, fillColor: C.light, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none));

/// A screen that loads with a future and shows Karen when something goes wrong.
class _Loader<T> extends StatelessWidget {
  final Future<T>? future;
  final Widget Function(T) builder;
  final VoidCallback onRetry;
  const _Loader({required this.future, required this.builder, required this.onRetry});
  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: future,
        builder: (_, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: C.p));
          if (s.hasError) {
            return ListView(padding: const EdgeInsets.all(24), children: [
              KarenSays(s.error is CloudError ? '${s.error}' : tr('Нет связи. Проверь интернет и попробуй ещё раз'), mood: Mood.sad),
              const SizedBox(height: 16),
              BigButton(tr('Ещё раз'), onTap: onRetry),
            ]);
          }
          return builder(s.data as T);
        },
      );
}

Scaffold _page(BuildContext context, String title, Widget body) => Scaffold(
      appBar: AppBar(backgroundColor: C.bg, surfaceTintColor: C.bg, title: Text(title, style: tx(22, w: FontWeight.w900)), leading: IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: C.ink))),
      body: SafeArea(child: body),
    );

// ---------- friends and duels ----------
class Duel {
  final String id, from, to;
  final int seed, fromScore, fromMs;
  final int? toScore, toMs;
  Duel(Map m)
      : id = '${m['id']}',
        from = '${m['from_id']}',
        to = '${m['to_id']}',
        seed = (m['seed'] as num).toInt(),
        fromScore = (m['from_score'] as num).toInt(),
        fromMs = (m['from_ms'] as num).toInt(),
        toScore = (m['to_score'] as num?)?.toInt(),
        toMs = (m['to_ms'] as num?)?.toInt();
  bool get done => toScore != null;
  String get other => from == save.userId ? to : from;
  int get myScore => from == save.userId ? fromScore : (toScore ?? 0);
  int get myMs => from == save.userId ? fromMs : (toMs ?? 0);
  int get theirScore => from == save.userId ? (toScore ?? 0) : fromScore;
  int get theirMs => from == save.userId ? (toMs ?? 0) : fromMs;
  /// 1 won, 0 a draw, -1 lost: more right answers wins, then less time.
  int get result => myScore != theirScore ? (myScore > theirScore ? 1 : -1) : (myMs == theirMs ? 0 : (myMs < theirMs ? 1 : -1));
}

class _FriendsData {
  final List<Profile> friends;
  final List<Duel> duels;
  final Map<String, Profile> people;
  _FriendsData(this.friends, this.duels, this.people);
}

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  Future<_FriendsData>? data;
  final code = TextEditingController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() => setState(() => data = () async {
        if (save.code.isEmpty) await loadMe();
        final f = await api('GET', 'arx_friends?select=friend_id');
        final ids = [for (final x in jsonOf(f) as List) '${x['friend_id']}'];
        final d = await api('GET', 'arx_duels?select=*&order=created_at.desc&limit=30');
        final duels = [for (final x in jsonOf(d) as List) Duel(x as Map)];
        final people = await profiles([...ids, ...duels.map((e) => e.other)]);
        final friends = [for (final id in ids) if (people[id] != null) people[id]!]..sort((a, b) => b.weekXp.compareTo(a.weekXp));
        return _FriendsData(friends, duels, people);
      }());

  Future<void> add() async {
    final c = code.text.trim().toUpperCase();
    if (c.length != 8) return toastHere(tr('Код друга — 8 букв и цифр'));
    if (c == save.code) return toastHere(tr('Это твой собственный код'));
    setState(() => busy = true);
    try {
      final r = await api('POST', 'rpc/arx_add_friend', body: {'friend_code': c});
      if (jsonOf(r) == null) {
        toastHere(tr('Нет игрока с таким кодом'));
      } else {
        code.clear();
        toastHere(tr('Друг добавлен!'));
        load();
      }
    } on CloudError catch (e) {
      toastHere('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  void toastHere(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(t, style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.snack, behavior: SnackBarBehavior.floating));
  }

  Future<void> remove(Profile p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Удалить {name} из друзей?', {'name': p.name}), style: tx(19, w: FontWeight.w900)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Нет'), style: tx(16, color: C.mut))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Удалить'), style: tx(16, color: C.red))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api('DELETE', 'arx_friends?or=(and(user_id.eq.${save.userId},friend_id.eq.${p.id}),and(user_id.eq.${p.id},friend_id.eq.${save.userId}))');
      load();
    } on CloudError catch (e) {
      toastHere('$e');
    }
  }

  Future<void> play({Profile? friend, Duel? answer}) async {
    final res = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => DuelScreen(friend: friend, answer: answer, name: friend?.name ?? '')));
    if (res == true) load();
  }

  @override
  Widget build(BuildContext context) => _page(
        context,
        tr('Друзья и дуэли'),
        RefreshIndicator(
          color: C.p,
          onRefresh: () async => load(),
          child: _Loader<_FriendsData>(
            future: data,
            onRetry: load,
            builder: (d) {
              final incoming = d.duels.where((x) => !x.done && x.to == save.userId).toList();
              final waiting = d.duels.where((x) => !x.done && x.from == save.userId).toList();
              final finished = d.duels.where((x) => x.done).take(10).toList();
              String who(String id) => d.people[id]?.name ?? '?';
              return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
                _card(
                  color: C.light,
                  border: C.p.withValues(alpha: .4),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('Твой код для друзей'), style: tx(14, w: FontWeight.w800, color: C.mut)),
                        Text(save.code.isEmpty ? '········' : save.code, style: tx(30, w: FontWeight.w900, color: C.accent, ls: 3)),
                      ]),
                    ),
                    IconButton(
                      onPressed: save.code.isEmpty
                          ? null
                          : () {
                              Clipboard.setData(ClipboardData(text: save.code));
                              toastHere(tr('Код скопирован'));
                            },
                      icon: const Icon(Icons.copy_rounded, color: C.p, size: 28),
                    ),
                  ]),
                ),
                Row(children: [
                  Expanded(child: TextField(controller: code, maxLength: 8, textCapitalization: TextCapitalization.characters, style: tx(20, w: FontWeight.w900, ls: 2), decoration: _field(tr('Код друга')))),
                  const SizedBox(width: 10),
                  _small(tr('Добавить'), onTap: busy ? null : add),
                ]),
                if (incoming.isNotEmpty) ...[
                  _title(tr('Тебя вызвали на дуэль!')),
                  for (final x in incoming)
                    _card(
                      border: C.gold,
                      child: Row(children: [
                        const Icon(Icons.sports_kabaddi_rounded, color: C.gold, size: 32),
                        const SizedBox(width: 10),
                        Expanded(child: Text(tr('{name} ждёт ответа', {'name': who(x.from)}), style: tx(17, w: FontWeight.w900))),
                        _small(tr('Играть'), color: C.gold, edge: C.goldD, onTap: () => play(answer: x)),
                      ]),
                    ),
                ],
                _title(tr('Друзья · {n}', {'n': d.friends.length})),
                if (d.friends.isEmpty) KarenSays(tr('Пока нет друзей. Отправь другу свой код, а его код введи выше — и вызывай на дуэль!'), mood: Mood.think, size: 80),
                for (final f in d.friends)
                  _card(
                    child: Row(children: [
                      AvatarPic(f.avatar, size: 42),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onLongPress: () => remove(f),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(f.name, overflow: TextOverflow.ellipsis, style: tx(17, w: FontWeight.w900)),
                            Text(tr('{xp} XP за неделю · серия {s}', {'xp': f.weekXp, 's': f.streak}), style: tx(13, w: FontWeight.w700, color: C.mut)),
                          ]),
                        ),
                      ),
                      _small(tr('Дуэль'), onTap: () => play(friend: f)),
                      IconButton(onPressed: () => remove(f), icon: Icon(Icons.close_rounded, color: C.lockD)),
                    ]),
                  ),
                if (waiting.isNotEmpty) ...[
                  _title(tr('Ждём ответа')),
                  for (final x in waiting)
                    _card(child: Text(tr('{name}: твой результат {s} из 10', {'name': who(x.to), 's': x.fromScore}), style: tx(16, w: FontWeight.w800, color: C.mut))),
                ],
                if (finished.isNotEmpty) ...[
                  _title(tr('Итоги дуэлей')),
                  for (final x in finished)
                    _card(
                      border: x.result > 0 ? C.green : x.result < 0 ? C.red : C.line,
                      child: Row(children: [
                        Icon(x.result > 0 ? Icons.emoji_events_rounded : x.result < 0 ? Icons.sentiment_dissatisfied_rounded : Icons.handshake_rounded, color: x.result > 0 ? C.gold : x.result < 0 ? C.red : C.mut, size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(x.result > 0 ? tr('Победа над {name}', {'name': who(x.other)}) : x.result < 0 ? tr('{name} победил(а)', {'name': who(x.other)}) : tr('Ничья с {name}', {'name': who(x.other)}), style: tx(16, w: FontWeight.w900)),
                            Text(tr('Ты: {a} за {t} с · соперник: {b} за {u} с', {'a': x.myScore, 't': (x.myMs / 1000).toStringAsFixed(1), 'b': x.theirScore, 'u': (x.theirMs / 1000).toStringAsFixed(1)}), style: tx(13, w: FontWeight.w700, color: C.mut)),
                          ]),
                        ),
                      ]),
                    ),
                ],
              ]);
            },
          ),
        ),
      );
}

/// Ten examples from one seed: both players get exactly the same ones, a little harder towards the end.
List<(String, int)> duelExamples(int seed) {
  final r = math.Random(seed);
  return [for (var i = 0; i < 10; i++) blitzExample(r, i * 2)];
}

/// A duel round: send a challenge to [friend], or answer the duel [answer] with the same examples.
class DuelScreen extends StatefulWidget {
  final Profile? friend;
  final Duel? answer;
  final String name;
  const DuelScreen({super.key, this.friend, this.answer, this.name = ''});
  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  late final int seed = widget.answer?.seed ?? math.Random().nextInt(1 << 30);
  late final List<(String, int)> ex = duelExamples(seed);
  final watch = Stopwatch();
  int k = 0, score = 0;
  String input = '';
  bool started = false, over = false, sending = false;
  String? error;
  int? flash; // 1 right, -1 wrong: a short colour on the answer box

  void type(String key) {
    if (over || flash != null) return;
    sfx.tap();
    setState(() {
      if (key == '⌫') {
        if (input.isNotEmpty) input = input.substring(0, input.length - 1);
        return;
      }
      if (input.length < 4) input += key;
    });
    final want = '${ex[k].$2}';
    if (input.length >= want.length) {
      final ok = input == want;
      ok ? sfx.right() : sfx.wrong();
      HapticFeedback.lightImpact();
      setState(() {
        flash = ok ? 1 : -1;
        if (ok) score++;
      });
      Timer(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        setState(() {
          flash = null;
          input = '';
          k++;
        });
        if (k >= ex.length) _finish();
      });
    }
  }

  Future<void> _finish() async {
    watch.stop();
    setState(() {
      over = true;
      sending = true;
      error = null;
    });
    final ms = math.max(1, watch.elapsedMilliseconds);
    try {
      if (widget.answer != null) {
        await api('POST', 'rpc/arx_answer_duel', body: {'duel': widget.answer!.id, 'score': score, 'ms': ms});
      } else {
        await api('POST', 'arx_duels', body: {'from_id': save.userId, 'to_id': widget.friend!.id, 'seed': seed, 'from_score': score, 'from_ms': ms}, extra: {'Prefer': 'return=minimal'});
      }
      if (score > 0) save.earn(score);
      await save.store();
      syncSoon();
      sfx.win();
    } on CloudError catch (e) {
      error = '$e';
    } catch (_) {
      error = tr('Нет связи. Проверь интернет и попробуй ещё раз');
    }
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.answer;
    final body = !started
        ? Column(children: [
            Align(alignment: Alignment.centerLeft, child: IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: C.mut, size: 30))),
            const Spacer(),
            const Icon(Icons.sports_kabaddi_rounded, color: C.p, size: 86),
            Text(tr('Дуэль'), style: tx(36, w: FontWeight.w900)),
            const SizedBox(height: 10),
            Text(a != null ? tr('Те же 10 примеров, что решал соперник. Больше верных ответов — победа, при равенстве побеждает тот, кто быстрее.') : tr('10 примеров на скорость. Потом {name} решит те же самые — кто больше и быстрее, тот победил.', {'name': widget.name}),
                textAlign: TextAlign.center, style: tx(18, w: FontWeight.w700, color: C.mut, h: 1.35)),
            const Spacer(),
            BigButton(tr('Старт'), onTap: () {
              sfx.tap();
              watch.start();
              setState(() => started = true);
            }),
          ])
        : over
            ? Column(children: [
                const Spacer(),
                Karen(size: 160, mood: score >= 8 ? Mood.cheer : Mood.happy),
                const SizedBox(height: 14),
                Text(tr('{n} из 10', {'n': score}), style: tx(36, w: FontWeight.w900, color: C.p)),
                Text(tr('Время: {t} с', {'t': (watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}), style: tx(18, w: FontWeight.w800, color: C.mut)),
                const SizedBox(height: 12),
                if (sending)
                  const CircularProgressIndicator(color: C.p)
                else if (error != null) ...[
                  Text(error!, textAlign: TextAlign.center, style: tx(16, w: FontWeight.w800, color: C.red)),
                  const SizedBox(height: 10),
                  TextButton(onPressed: _finish, child: Text(tr('ОТПРАВИТЬ ЕЩЁ РАЗ'), style: tx(16, w: FontWeight.w900, color: C.p))),
                ] else if (a != null) ...[
                  Text(
                      score != a.fromScore
                          ? (score > a.fromScore ? tr('Победа! У соперника {n} из 10.', {'n': a.fromScore}) : tr('Соперник решил больше: {n} из 10.', {'n': a.fromScore}))
                          : (watch.elapsedMilliseconds < a.fromMs ? tr('Поровну, но ты быстрее — победа!') : tr('Поровну, но соперник был быстрее.')),
                      textAlign: TextAlign.center,
                      style: tx(19, w: FontWeight.w900)),
                ] else
                  Text(tr('Вызов отправлен! Итог появится, когда {name} сыграет.', {'name': widget.name}), textAlign: TextAlign.center, style: tx(18, w: FontWeight.w800)),
                const Spacer(),
                BigButton(tr('Готово'), onTap: sending ? null : () => Navigator.pop(context, error == null)),
              ])
            : Column(children: [
                Row(children: [
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(value: k / ex.length, minHeight: 16, backgroundColor: C.line, color: C.p))),
                  const SizedBox(width: 12),
                  Text('${math.min(k + 1, 10)}/10', style: tx(20, w: FontWeight.w900)),
                ]),
                const Spacer(),
                Text('${ex[math.min(k, 9)].$1} =', style: tx(46, w: FontWeight.w900)),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  height: 76,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: flash == 1 ? C.greenL : flash == -1 ? C.redL : C.light, borderRadius: BorderRadius.circular(18), border: Border.all(color: flash == 1 ? C.green : flash == -1 ? C.red : C.p.withValues(alpha: .35), width: 2.5)),
                  child: Text(input.isEmpty ? '?' : input, style: tx(40, w: FontWeight.w900, color: input.isEmpty ? C.p.withValues(alpha: .35) : C.ink)),
                ),
                const Spacer(),
                for (final row in const [
                  ['1', '2', '3'],
                  ['4', '5', '6'],
                  ['7', '8', '9'],
                  ['', '0', '⌫'],
                ])
                  Row(children: [
                    for (final key in row)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: key.isEmpty
                              ? const SizedBox()
                              : Chunky(
                                  onTap: () => type(key),
                                  color: C.card,
                                  edge: C.line,
                                  border: C.line,
                                  depth: 4,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  child: key == '⌫' ? Icon(Icons.backspace_rounded, color: C.mut) : Text(key, style: tx(28, w: FontWeight.w900, color: C.ink)),
                                ),
                        ),
                      ),
                  ]),
              ]);
    return PopScope(canPop: !started || over, child: Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: body))));
  }
}

// ---------- teacher classes ----------
class ClassInfo {
  final String id, code, name, teacher;
  ClassInfo(Map m)
      : id = '${m['id']}',
        code = '${m['code']}',
        name = '${m['name']}',
        teacher = '${m['teacher']}';
  bool get mine => teacher == save.userId;
}

Lesson? lessonById(String id) {
  for (final t in tracks) {
    for (final l in t.lessons) {
      if (l.id == id) return l;
    }
  }
  return null;
}

String _date(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}.${p[1]}' : iso;
}

class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key});
  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  Future<List<ClassInfo>>? data;
  final code = TextEditingController(), name = TextEditingController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() => setState(() => data = () async {
        final r = await api('GET', 'arx_classes?select=id,code,name,teacher&order=created_at');
        return [for (final x in jsonOf(r) as List) ClassInfo(x as Map)];
      }());

  void say(String t) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(t, style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.snack, behavior: SnackBarBehavior.floating));

  Future<void> join() async {
    final c = code.text.trim().toUpperCase();
    if (c.length != 6) return say(tr('Код класса — 6 букв и цифр'));
    setState(() => busy = true);
    try {
      final r = await api('POST', 'rpc/arx_join_class', body: {'class_code': c});
      if (jsonOf(r) == null) {
        say(tr('Нет класса с таким кодом'));
      } else {
        code.clear();
        say(tr('Ты в классе!'));
        load();
      }
    } on CloudError catch (e) {
      say('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> create() async {
    final n = name.text.trim();
    if (n.length < 2) return say(tr('Напиши название класса, например «3 Б»'));
    setState(() => busy = true);
    try {
      await api('POST', 'arx_classes', body: {'name': n, 'teacher': save.userId}, extra: {'Prefer': 'return=minimal'});
      name.clear();
      load();
    } on CloudError catch (e) {
      say('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => _page(
        context,
        tr('Класс'),
        _Loader<List<ClassInfo>>(
          future: data,
          onRetry: load,
          builder: (list) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
            if (list.isEmpty) KarenSays(tr('Учитель создаёт класс и даёт ученикам код. Ученики вводят код — и учитель видит их успехи и задаёт домашние задания.'), mood: Mood.wave, size: 80),
            for (final c in list)
              GestureDetector(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => ClassScreen(c)));
                  load();
                },
                child: _card(
                  border: C.p.withValues(alpha: .4),
                  child: Row(children: [
                    Icon(c.mine ? Icons.co_present_rounded : Icons.groups_rounded, color: C.p, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: tx(19, w: FontWeight.w900)),
                        Text(c.mine ? tr('Ты учитель · код {c}', {'c': c.code}) : tr('Ты ученик'), style: tx(14, w: FontWeight.w700, color: C.mut)),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: C.mut),
                  ]),
                ),
              ),
            _title(tr('Я ученик: войти в класс')),
            Row(children: [
              Expanded(child: TextField(controller: code, maxLength: 6, textCapitalization: TextCapitalization.characters, style: tx(20, w: FontWeight.w900, ls: 3), decoration: _field(tr('Код класса')))),
              const SizedBox(width: 10),
              _small(tr('Войти'), onTap: busy ? null : join),
            ]),
            _title(tr('Я учитель: создать класс')),
            Row(children: [
              Expanded(child: TextField(controller: name, maxLength: 40, style: tx(18, w: FontWeight.w800), decoration: _field(tr('Название, например «3 Б»')))),
              const SizedBox(width: 10),
              _small(tr('Создать'), onTap: busy ? null : create),
            ]),
          ]),
        ),
      );
}

class _Student {
  final Profile p;
  final Set<String> done;
  final int lessons, xp;
  final List<Map<String, dynamic>> mistakes;
  _Student(this.p, this.done, this.lessons, this.xp, this.mistakes);
}

/// One mistake as the teacher sees it: the example and the right answer.
String mistakeText(Map<String, dynamic> m) {
  try {
    final e = mistakeFromJson(m);
    return switch (e.kind) {
      ExKind.flash => '${fmt(e.numbers)} = ${e.answer}',
      ExKind.setAbacus => e.prompt,
      ExKind.readAbacus => tr('Прочитать число на абакусе: {n}', {'n': e.value}),
      _ => tr('{p} → ответ {a}', {'p': e.prompt, 'a': e.answer}),
    };
  } catch (_) {
    return '?';
  }
}

class _ClassData {
  final List<_Student> students;
  final List<Map> homework;
  _ClassData(this.students, this.homework);
}

class ClassScreen extends StatefulWidget {
  final ClassInfo c;
  const ClassScreen(this.c, {super.key});
  @override
  State<ClassScreen> createState() => _ClassScreenState();
}

class _ClassScreenState extends State<ClassScreen> {
  Future<_ClassData>? data;
  ClassInfo get c => widget.c;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() => setState(() => data = () async {
        final m = await api('GET', 'arx_class_members?select=user_id&class_id=eq.${c.id}');
        final ids = [for (final x in jsonOf(m) as List) '${x['user_id']}'];
        final h = await api('GET', 'arx_homework?select=id,lesson,due&class_id=eq.${c.id}&order=due');
        final people = await profiles(ids);
        final progress = <String, Map>{};
        if (c.mine && ids.isNotEmpty) {
          final p = await api('GET', 'arx_progress?select=id,data&id=in.(${ids.join(',')})');
          for (final x in jsonOf(p) as List) {
            progress['${x['id']}'] = (x['data'] as Map?) ?? const {};
          }
        }
        final students = [
          for (final id in ids)
            if (people[id] != null)
              _Student(people[id]!, {...((progress[id]?['done'] as List?) ?? const []).map((e) => '$e')}, (progress[id]?['lessons'] as num?)?.toInt() ?? 0, (progress[id]?['xp'] as num?)?.toInt() ?? 0,
                  [for (final m in (progress[id]?['mistakes'] as List?) ?? const []) Map<String, dynamic>.from(m as Map)]),
        ]..sort((a, b) => b.p.weekXp.compareTo(a.p.weekXp));
        return _ClassData(students, [for (final x in jsonOf(h) as List) x as Map]);
      }());

  void say(String t) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(t, style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.snack, behavior: SnackBarBehavior.floating));

  Future<bool> sure(String q) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(q, style: tx(19, w: FontWeight.w900)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Нет'), style: tx(16, color: C.mut))),
            TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Да'), style: tx(16, color: C.red))),
          ],
        ),
      ) ==
      true;

  Future<void> run(Future<void> Function() f) async {
    try {
      await f();
      load();
    } on CloudError catch (e) {
      say('$e');
    }
  }

  void showStudent(_Student s) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: C.card,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        builder: (_) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: .7,
          builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 20, 20, 30), children: [
            Row(children: [
              AvatarPic(s.p.avatar, size: 52),
              const SizedBox(width: 12),
              Expanded(child: Text(s.p.name, style: tx(24, w: FontWeight.w900))),
            ]),
            const SizedBox(height: 10),
            Text(tr('{l} уроков · {xp} опыта всего · серия {s}', {'l': s.lessons, 'xp': s.xp, 's': s.p.streak}), style: tx(15, w: FontWeight.w800, color: C.mut)),
            const SizedBox(height: 16),
            Text(tr('Ошибки, которые ещё повторяет · {n}', {'n': s.mistakes.length}), style: tx(19, w: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(tr('Пример уходит из списка, когда ученик решит его верно три раза.'), style: tx(13, w: FontWeight.w700, color: C.mut)),
            const SizedBox(height: 10),
            if (s.mistakes.isEmpty) Text(tr('Ошибок нет — молодец!'), style: tx(16, w: FontWeight.w800, color: C.green)),
            for (final m in s.mistakes.reversed)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: C.redL, borderRadius: BorderRadius.circular(14)),
                child: Text(mistakeText(m), style: tx(17, w: FontWeight.w800)),
              ),
          ]),
        ),
      );

  Future<void> addHomework() async {
    final lesson = await showModalBottomSheet<Lesson>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (s) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .8,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 20, 20, 30), children: [
          Text(tr('Какой урок задать?'), style: tx(22, w: FontWeight.w900)),
          for (final t in tracks)
            for (final u in t.units) ...[
              Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Text('${t.title} · ${u.title}', style: tx(15, w: FontWeight.w900, color: C.p))),
              for (final l in u.lessons) ListTile(contentPadding: EdgeInsets.zero, title: Text(l.title, style: tx(17, w: FontWeight.w800)), onTap: () => Navigator.pop(s, l)),
            ],
        ]),
      ),
    );
    if (lesson == null || !mounted) return;
    final now = DateTime.now();
    final due = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 60)), initialDate: now.add(const Duration(days: 2)), helpText: tr('К какому дню?'));
    if (due == null) return;
    await run(() => api('POST', 'arx_homework', body: {'class_id': c.id, 'lesson': lesson.id, 'due': due.toIso8601String().substring(0, 10)}, extra: {'Prefer': 'return=minimal'}));
  }

  @override
  Widget build(BuildContext context) => _page(
        context,
        c.name,
        RefreshIndicator(
          color: C.p,
          onRefresh: () async => load(),
          child: _Loader<_ClassData>(
            future: data,
            onRetry: load,
            builder: (d) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
              if (c.mine)
                _card(
                  color: C.light,
                  border: C.p.withValues(alpha: .4),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('Код класса для учеников'), style: tx(14, w: FontWeight.w800, color: C.mut)),
                        Text(c.code, style: tx(32, w: FontWeight.w900, color: C.accent, ls: 4)),
                      ]),
                    ),
                    IconButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: c.code));
                          say(tr('Код скопирован'));
                        },
                        icon: const Icon(Icons.copy_rounded, color: C.p, size: 28)),
                  ]),
                ),
              Row(children: [
                Expanded(child: _title(tr('Домашние задания'))),
                if (c.mine) _small(tr('Задать'), onTap: addHomework),
              ]),
              if (d.homework.isEmpty) Text(c.mine ? tr('Заданий пока нет. Нажми «Задать» и выбери урок.') : tr('Заданий пока нет.'), style: tx(15, w: FontWeight.w700, color: C.mut)),
              for (final h in d.homework)
                () {
                  final l = lessonById('${h['lesson']}');
                  final did = save.done.contains('${h['lesson']}');
                  final count = d.students.where((s) => s.done.contains('${h['lesson']}')).length;
                  return _card(
                    border: !c.mine && did ? C.green : C.line,
                    child: Row(children: [
                      Icon(!c.mine && did ? Icons.check_circle_rounded : Icons.menu_book_rounded, color: !c.mine && did ? C.green : C.p, size: 30),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(l?.title ?? '${h['lesson']}', style: tx(17, w: FontWeight.w900)),
                          Text(c.mine ? tr('до {d} · сделали {a} из {b}', {'d': _date('${h['due']}'), 'a': count, 'b': d.students.length}) : (did ? tr('Готово!') : tr('до {d}', {'d': _date('${h['due']}')})), style: tx(13, w: FontWeight.w700, color: C.mut)),
                        ]),
                      ),
                      if (!c.mine && !did && l != null)
                        _small(tr('Начать'), onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => LessonScreen(lesson: l)));
                          if (mounted) setState(() {});
                        }),
                      if (c.mine) IconButton(onPressed: () => run(() => api('DELETE', 'arx_homework?id=eq.${h['id']}')), icon: Icon(Icons.delete_outline_rounded, color: C.lockD)),
                    ]),
                  );
                }(),
              _title(tr('Ученики · {n}', {'n': d.students.length})),
              if (d.students.isEmpty) Text(tr('Пока никого. Дай ученикам код класса.'), style: tx(15, w: FontWeight.w700, color: C.mut)),
              for (final s in d.students)
                GestureDetector(
                  onTap: c.mine ? () => showStudent(s) : null,
                  child: _card(
                  child: Row(children: [
                    AvatarPic(s.p.avatar, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.p.id == save.userId ? tr('{name} (ты)', {'name': s.p.name}) : s.p.name, overflow: TextOverflow.ellipsis, style: tx(17, w: FontWeight.w900)),
                        Text(
                            c.mine
                                ? tr('{l} уроков · {xp} XP за неделю · серия {s}', {'l': s.lessons, 'xp': s.p.weekXp, 's': s.p.streak})
                                : tr('{xp} XP за неделю', {'xp': s.p.weekXp}),
                            style: tx(13, w: FontWeight.w700, color: C.mut)),
                      ]),
                    ),
                    if (c.mine)
                      IconButton(
                          onPressed: () async {
                            if (await sure(tr('Убрать {name} из класса?', {'name': s.p.name}))) run(() => api('DELETE', 'arx_class_members?class_id=eq.${c.id}&user_id=eq.${s.p.id}'));
                          },
                          icon: Icon(Icons.person_remove_rounded, color: C.lockD)),
                  ]),
                )),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () async {
                  if (c.mine) {
                    if (await sure(tr('Удалить класс «{n}»? Задания тоже удалятся.', {'n': c.name}))) {
                      await run(() => api('DELETE', 'arx_classes?id=eq.${c.id}'));
                      if (context.mounted) Navigator.pop(context);
                    }
                  } else if (await sure(tr('Выйти из класса «{n}»?', {'n': c.name}))) {
                    await run(() => api('DELETE', 'arx_class_members?class_id=eq.${c.id}&user_id=eq.${save.userId}'));
                    if (context.mounted) Navigator.pop(context);
                  }
                },
                child: Text(c.mine ? tr('УДАЛИТЬ КЛАСС') : tr('ВЫЙТИ ИЗ КЛАССА'), style: tx(16, w: FontWeight.w900, color: C.red)),
              ),
            ]),
          ),
        ),
      );
}

// ---------- the report for parents ----------
String parentReport() {
  save.tick();
  final abacus = abacusTrack.lessons.where((l) => save.done.contains(l.id)).length;
  final mental = mentalTrack.lessons.where((l) => save.done.contains(l.id)).length;
  final name = save.name.isEmpty ? tr('Ученик') : save.name;
  return [
    tr('Отчёт об успехах: {name}', {'name': name}),
    tr('Опыт за эту неделю: {n} XP', {'n': save.weekXp}),
    tr('Серия дней подряд: {n} (лучшая: {b})', {'n': save.streak, 'b': save.bestStreak}),
    tr('Уроки на абакусе: {a} из {b}', {'a': abacus, 'b': abacusTrack.lessons.length}),
    tr('Уроки быстрого счёта: {a} из {b}', {'a': mental, 'b': mentalTrack.lessons.length}),
    tr('Уроков без ошибок: {a} из {b}', {'a': save.perfect, 'b': save.lessons}),
    tr('Рекорд «Молнии»: {n} примеров за минуту', {'n': save.blitzBest}),
    tr('Ошибок ждут повторения: {n}', {'n': save.mistakes.length}),
    '',
    tr('Mental Math — {url}', {'url': siteUrl}),
  ].join('\n');
}

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final text = parentReport();
    final lines = text.split('\n');
    return _page(
      context,
      tr('Отчёт для родителей'),
      ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
        KarenSays(tr('Покажи этот отчёт маме или папе — или скопируй и отправь в мессенджер.'), mood: Mood.happy, size: 80),
        const SizedBox(height: 14),
        _card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lines.first, style: tx(20, w: FontWeight.w900)),
            const SizedBox(height: 8),
            for (final l in lines.skip(1).where((l) => l.isNotEmpty)) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• $l', style: tx(16, w: FontWeight.w700, h: 1.3))),
          ]),
        ),
        const SizedBox(height: 10),
        BigButton(tr('Скопировать отчёт'), onTap: () {
          Clipboard.setData(ClipboardData(text: text));
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Отчёт скопирован'), style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.snack, behavior: SnackBarBehavior.floating));
        }),
      ]),
    );
  }
}
