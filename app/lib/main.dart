// Arithmetix — learn mental arithmetic with Karen the owl: a soroban course and mental tricks,
// short lessons, hearts, XP, a daily streak and a weekly league.
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'cloud.dart';
import 'course.dart';
import 'avatars.dart';
import 'i18n.dart';
import 'karen.dart';
import 'lesson_screen.dart';
import 'save.dart';
import 'sound.dart';
import 'theme.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  usePathUrlStrategy(); // web: the address fragment is left for the email link, not used for routes
  await save.load();
  appLang.value = save.lang.isEmpty ? deviceLang() : langFromCode(save.lang);
  sfx.on = save.sound;
  // web: opened from the confirmation email → sign in with the session from the link
  String? linkResult;
  if (kIsWeb) {
    linkResult = await sessionFromLink(Uri.base.fragment);
    if (linkResult != null) SystemNavigator.routeInformationUpdated(uri: Uri.parse('/'), replace: true);
  }
  runApp(ArithmetixApp(message: linkResult == '' ? tr('Почта подтверждена! Добро пожаловать в лигу.') : linkResult));
  if (save.signedIn && linkResult == null) unawaited(pullAndMerge().catchError((_) {}));
}

class ArithmetixApp extends StatelessWidget {
  final String? message; // shown once at start (e.g. after the email link)
  const ArithmetixApp({super.key, this.message});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Lang>(
      valueListenable: appLang,
      // keyed by language: every open screen is rebuilt in the new language at once
      builder: (_, l, _) => MaterialApp(
        key: ValueKey(l),
        title: 'Arithmetix',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Nunito', colorScheme: ColorScheme.fromSeed(seedColor: C.p), scaffoldBackgroundColor: C.bg, useMaterial3: true),
        home: Builder(builder: (context) {
          if (message != null && !_toastShown) {
            _toastShown = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) toast(context, message!);
            });
          }
          return save.onboarded ? const Home() : const Welcome();
        }),
      ));
}

bool _toastShown = false; // the start message is shown once, not again after a language switch

void setLang(Lang l) {
  save.lang = l.name;
  save.store(touch: false);
  appLang.value = l;
}

// Русский · Кыргызча · English — the language switch on the first screen and in the profile.
class LangPicker extends StatelessWidget {
  const LangPicker({super.key});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        for (final l in Lang.values)
          Chunky(
            onTap: () => setLang(l),
            color: lang == l ? C.light : Colors.white,
            edge: lang == l ? C.p : C.line,
            border: lang == l ? C.p : C.line,
            depth: 3,
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(langNames[l]!, style: tx(15, w: FontWeight.w900, color: lang == l ? C.pd : C.ink)),
          ),
      ]);
}

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text, style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.ink, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))));
}

// ---------- first launch ----------
class Welcome extends StatefulWidget {
  const Welcome({super.key});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  int step = 0;
  int goal = 20;
  final name = TextEditingController();

  void go() {
    save.name = name.text.trim();
    save.dailyGoal = goal;
    save.onboarded = true;
    save.store();
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const Home()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      Column(children: [
        const SizedBox(height: 4),
        const LangPicker(),
        const Spacer(),
        const Karen(size: 210, mood: Mood.wave),
        const SizedBox(height: 22),
        Text(tr('Привет! Я Карэн'), style: tx(32, w: FontWeight.w900)),
        const SizedBox(height: 10),
        Text(tr('Научу тебя считать в уме быстрее калькулятора — на абакусе и без него. По 5 минут в день.'), textAlign: TextAlign.center, style: tx(18, w: FontWeight.w700, color: C.mut, h: 1.35)),
        const Spacer(),
        BigButton(tr('Начать'), onTap: () => setState(() => step = 1)),
        const SizedBox(height: 12),
        TextButton(
            onPressed: () async {
              final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AuthScreen(login: true)));
              if (ok == true && context.mounted) {
                save.onboarded = true;
                save.store();
                Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const Home()));
              }
            },
            child: Text(tr('У МЕНЯ УЖЕ ЕСТЬ АККАУНТ'), style: tx(16, w: FontWeight.w900, color: C.p))),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 20),
        KarenSays(tr('Как тебя зовут? Так ты будешь видеть себя в лиге.'), mood: Mood.idle),
        const SizedBox(height: 26),
        TextField(
          controller: name,
          maxLength: 16,
          textCapitalization: TextCapitalization.words,
          style: tx(22, w: FontWeight.w800),
          decoration: InputDecoration(hintText: tr('Имя'), filled: true, fillColor: C.light, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)),
          onChanged: (_) => setState(() {}),
        ),
        const Spacer(),
        BigButton(tr('Дальше'), onTap: name.text.trim().length >= 2 ? () => setState(() => step = 2) : null),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 20),
        KarenSays(tr('Выбери аватар — так тебя увидят в лиге.'), mood: Mood.happy),
        const SizedBox(height: 26),
        Center(child: AvatarGrid(selected: save.avatar, onPick: (i) => setState(() => save.avatar = i), size: 60)),
        const Spacer(),
        BigButton(tr('Дальше'), onTap: () => setState(() => step = 3)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 20),
        KarenSays(tr('Сколько заниматься каждый день?'), mood: Mood.think),
        const SizedBox(height: 22),
        for (final (g, t, d) in [(10, tr('Легко'), tr('5 минут')), (20, tr('Нормально'), tr('10 минут')), (30, tr('Серьёзно'), tr('15 минут')), (50, tr('Интенсивно'), tr('20 минут'))])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Chunky(
              onTap: () => setState(() => goal = g),
              color: goal == g ? C.light : Colors.white,
              edge: goal == g ? C.p : C.line,
              border: goal == g ? C.p : C.line,
              depth: 4,
              child: Row(children: [
                Expanded(child: Text(t, overflow: TextOverflow.ellipsis, style: tx(19, w: FontWeight.w900, color: goal == g ? C.pd : C.ink))),
                const SizedBox(width: 8),
                Text(d, style: tx(16, w: FontWeight.w700, color: C.mut)),
              ]),
            ),
          ),
        const Spacer(),
        BigButton(tr('Поехали!'), onTap: go),
      ]),
    ];
    return Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(24), child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(step), child: pages[step])))));
  }
}

// ---------- the app with three tabs ----------
class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  static int lastTab = 0; // kept when the app is rebuilt for a new language
  int tab = lastTab;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) => checkForUpdate(context));
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) refresh();
  }

  void refresh() {
    if (!mounted) return;
    save.tick();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pages = [LearnTab(onChange: refresh), const LeagueTab(), ProfileTab(onChange: refresh)];
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line, width: 2))),
        child: SafeArea(
          child: Row(children: [
            for (final (k, icon, label) in [(0, Icons.school_rounded, tr('Учёба')), (1, Icons.emoji_events_rounded, tr('Лига')), (2, Icons.person_rounded, tr('Профиль'))])
              Expanded(
                child: InkWell(
                  onTap: () {
                    sfx.tap();
                    setState(() => tab = lastTab = k);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, color: tab == k ? C.p : C.lockD, size: 30),
                      Text(label, style: tx(13, w: FontWeight.w900, color: tab == k ? C.p : C.mut)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

Widget topBar() => Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Stat(Icons.local_fire_department_rounded, save.streak > 0 && save.lastDay == dayKey() ? C.flame : C.lockD, '${save.streak}'),
        Stat(Icons.diamond_rounded, const Color(0xFF3AA0FF), '${save.gems}'),
        Stat(Icons.bolt_rounded, C.gold, '${save.todayXp}/${save.dailyGoal}'),
        Stat(Icons.favorite_rounded, C.red, '${save.hearts}'),
      ]),
    );

// ---------- learning path ----------
class LearnTab extends StatefulWidget {
  final VoidCallback onChange;
  const LearnTab({super.key, required this.onChange});
  @override
  State<LearnTab> createState() => _LearnTabState();
}

class _LearnTabState extends State<LearnTab> {
  int track = 0;

  Future<void> open(Lesson l) async {
    save.tick();
    if (save.hearts <= 0) {
      final w = save.nextHeart;
      toast(context, tr('Жизни закончились. Новая через {n} мин.', {'n': w.inMinutes + 1}));
      return;
    }
    sfx.tap();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => LessonScreen(lesson: l)));
    widget.onChange();
    if (mounted) setState(() {});
  }

  void sheet(Lesson l, bool done) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: C.p, borderRadius: BorderRadius.circular(26)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.title, style: tx(24, w: FontWeight.w900, color: Colors.white)),
          const SizedBox(height: 6),
          Text(done ? tr('Пройден. Повтори, чтобы закрепить: +10 опыта') : tr('Новый урок: +10 опыта'), style: tx(16, w: FontWeight.w700, color: Colors.white.withValues(alpha: .85))),
          const SizedBox(height: 18),
          BigButton(done ? tr('Повторить') : tr('Начать'), color: Colors.white, edge: const Color(0xFFD9D2FF), textColor: C.p, onTap: () {
            Navigator.pop(c);
            open(l);
          }),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = tracks[track];
    final all = t.lessons;
    final current = all.indexWhere((l) => !save.done.contains(l.id));
    final half = MediaQuery.of(context).size.width / 2;
    var idx = 0;
    final children = <Widget>[];
    for (final u in t.units) {
      children.add(Container(
        margin: const EdgeInsets.fromLTRB(16, 18, 16, 8),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: C.p, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: C.pd, offset: Offset(0, 5))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Раздел {n}', {'n': t.units.indexOf(u) + 1}).toUpperCase(), style: tx(13, w: FontWeight.w900, color: Colors.white.withValues(alpha: .8), ls: .7)),
          Text(u.title, style: tx(21, w: FontWeight.w900, color: Colors.white)),
          Text(u.subtitle, style: tx(14, w: FontWeight.w700, color: Colors.white.withValues(alpha: .85))),
        ]),
      ));
      for (final l in u.lessons) {
        final k = idx++;
        final done = save.done.contains(l.id);
        final isNow = k == current;
        final open = done || isNow;
        final dx = const [0.0, -70.0, -100.0, -70.0, 0.0, 70.0, 100.0, 70.0][k % 8];
        children.add(SizedBox(
          height: 108,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            Transform.translate(
              offset: Offset(dx, 0),
              child: _Node(done: done, now: isNow, onTap: open ? () => sheet(l, done) : () => toast(context, tr('Сначала пройди предыдущие уроки'))),
            ),
            if (isNow)
              Positioned(
                left: dx > 0 ? null : half + dx + 56,
                right: dx > 0 ? half - dx + 56 : null,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Karen(size: 70, mood: Mood.wave),
                  Text(l.title, style: tx(13, w: FontWeight.w900, color: C.pd)),
                ]),
              ),
          ]),
        ));
      }
    }
    if (current < 0) {
      children.add(Padding(padding: const EdgeInsets.all(24), child: KarenSays(tr('Ты прошёл весь курс «{t}»! Повторяй уроки, чтобы не забыть.', {'t': t.title}), mood: Mood.cheer)));
    }
    return Column(children: [
      topBar(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: C.light, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            for (var k = 0; k < tracks.length; k++)
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => track = k),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(color: track == k ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                    child: Text(tracks[k].title, textAlign: TextAlign.center, style: tx(16, w: FontWeight.w900, color: track == k ? C.p : C.mut)),
                  ),
                ),
              ),
          ]),
        ),
      ),
      Expanded(child: ListView(key: PageStorageKey('path$track'), padding: const EdgeInsets.only(bottom: 40), children: children)),
    ]);
  }
}

class _Node extends StatefulWidget {
  final bool done, now;
  final VoidCallback onTap;
  const _Node({required this.done, required this.now, required this.onTap});
  @override
  State<_Node> createState() => _NodeState();
}

class _NodeState extends State<_Node> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.done || widget.now;
    final node = SizedBox(
      width: 80,
      child: Chunky(
        onTap: widget.onTap,
        color: on ? C.p : C.lock,
        edge: on ? C.pd : C.lockD,
        radius: 40,
        depth: 7,
        padding: const EdgeInsets.all(18),
        child: Icon(widget.done ? Icons.check_rounded : widget.now ? Icons.star_rounded : Icons.lock_rounded, color: on ? Colors.white : C.lockD, size: 36),
      ),
    );
    if (!widget.now) return node;
    return AnimatedBuilder(
      animation: c,
      builder: (_, child) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.p.withValues(alpha: .15 + c.value * .25), width: 6)),
        child: child,
      ),
      child: node,
    );
  }
}

// ---------- league ----------
class LeagueTab extends StatefulWidget {
  const LeagueTab({super.key});
  @override
  State<LeagueTab> createState() => _LeagueTabState();
}

class _LeagueTabState extends State<LeagueTab> {
  Future<List<LeagueRow>>? rows;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    setState(() => rows = () async {
          if (save.signedIn) {
            try {
              await pushAll();
            } catch (_) {}
          }
          return league();
        }());
  }

  @override
  Widget build(BuildContext context) {
    final left = 8 - bishkekNow().weekday;
    return Column(children: [
      topBar(),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Row(children: [
          const Icon(Icons.emoji_events_rounded, color: C.gold, size: 44),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Лига недели'), style: tx(26, w: FontWeight.w900)),
              Text(tr('Итоги через {n} {d}. Опыт за уроки — очки в лиге.', {'n': left, 'd': daysWord(left)}), style: tx(14, w: FontWeight.w700, color: C.mut)),
            ]),
          ),
        ]),
      ),
      if (!save.signedIn)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            KarenSays(tr('Войди или создай аккаунт, чтобы попасть в лигу и сохранить прогресс в облаке.'), mood: Mood.wave),
            const SizedBox(height: 16),
            BigButton(tr('Войти или создать аккаунт'), onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
              if (mounted) load();
            }),
          ]),
        ),
      Expanded(
        child: RefreshIndicator(
          color: C.p,
          onRefresh: () async => load(),
          child: FutureBuilder<List<LeagueRow>>(
            future: rows,
            builder: (_, s) {
              if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: C.p));
              if (s.hasError) {
                return ListView(children: [Padding(padding: EdgeInsets.all(24), child: KarenSays(tr('Не получилось загрузить лигу. Проверь интернет и потяни вниз, чтобы обновить.'), mood: Mood.sad))]);
              }
              final l = s.data!;
              if (l.isEmpty) return ListView(children: [Padding(padding: EdgeInsets.all(24), child: KarenSays(tr('На этой неделе пока никто не набрал опыт. Пройди урок — и будешь первым!'), mood: Mood.think))]);
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
                itemCount: l.length,
                itemBuilder: (_, k) {
                  final r = l[k];
                  final me = r.id == save.userId;
                  final medal = k < 3 ? [C.gold, const Color(0xFFB8C2CC), const Color(0xFFD08A4E)][k] : null;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: me ? C.light : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: me ? C.p : C.line, width: 2)),
                    child: Row(children: [
                      SizedBox(width: 36, child: medal != null ? Icon(Icons.workspace_premium_rounded, color: medal, size: 30) : Text('${k + 1}', textAlign: TextAlign.center, style: tx(18, w: FontWeight.w900, color: C.mut))),
                      const SizedBox(width: 8),
                      if (me || r.avatar != null)
                        AvatarPic(me ? save.avatar : r.avatar!, size: 40)
                      else
                        CircleAvatar(radius: 20, backgroundColor: C.p.withValues(alpha: .15), child: Text(r.name.isEmpty ? '?' : r.name.characters.first.toUpperCase(), style: tx(18, w: FontWeight.w900, color: C.p))),
                      const SizedBox(width: 12),
                      Expanded(child: Text(me ? tr('{name} (ты)', {'name': r.name}) : r.name, overflow: TextOverflow.ellipsis, style: tx(17, w: FontWeight.w800))),
                      Text('${r.xp} XP', style: tx(17, w: FontWeight.w900, color: C.mut)),
                    ]),
                  );
                },
              );
            },
          ),
        ),
      ),
    ]);
  }
}

// ---------- profile ----------
class ProfileTab extends StatefulWidget {
  final VoidCallback onChange;
  const ProfileTab({super.key, required this.onChange});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  @override
  Widget build(BuildContext context) {
    Widget stat(IconData i, Color c, String v, String l) => Expanded(
          child: Container(
            margin: const EdgeInsets.all(5),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line, width: 2)),
            child: Row(children: [
              Icon(i, color: c, size: 28),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: tx(19, w: FontWeight.w900)), Text(l, style: tx(13, w: FontWeight.w700, color: C.mut))])),
            ]),
          ),
        );
    final goal = (save.todayXp / save.dailyGoal).clamp(0.0, 1.0);
    Future<void> pickAvatar() => showModalBottomSheet(
          context: context,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
          builder: (c) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(tr('Выбери аватар'), style: tx(22, w: FontWeight.w900)),
                const SizedBox(height: 18),
                AvatarGrid(
                    selected: save.avatar,
                    onPick: (i) {
                      setState(() => save.avatar = i);
                      save.store();
                      syncSoon();
                      Navigator.pop(c);
                    }),
              ]),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
      Row(children: [
        GestureDetector(
          onTap: pickAvatar,
          child: Stack(clipBehavior: Clip.none, children: [
            AvatarPic(save.avatar, size: 90),
            Positioned(right: -2, bottom: -2, child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: C.p, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)), child: const Icon(Icons.edit_rounded, size: 16, color: Colors.white))),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(save.name.isEmpty ? tr('Ученик') : save.name, style: tx(26, w: FontWeight.w900)),
            Text(tr('Уровень {n} · {a}', {'n': save.level, 'a': save.signedIn ? save.email : tr('без аккаунта')}), style: tx(14, w: FontWeight.w700, color: C.mut)),
          ]),
        ),
      ]),
      const SizedBox(height: 16),
      Text(tr('Цель на сегодня'), style: tx(20, w: FontWeight.w900)),
      const SizedBox(height: 8),
      ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(value: goal, minHeight: 18, backgroundColor: C.line, color: C.gold)),
      const SizedBox(height: 4),
      Text(tr('{a} из {b} XP', {'a': save.todayXp, 'b': save.dailyGoal}), style: tx(14, w: FontWeight.w800, color: C.mut)),
      const SizedBox(height: 18),
      Text(tr('Статистика'), style: tx(20, w: FontWeight.w900)),
      const SizedBox(height: 6),
      Row(children: [stat(Icons.local_fire_department_rounded, C.flame, '${save.streak}', tr('серия дней')), stat(Icons.bolt_rounded, C.gold, '${save.xp}', tr('всего опыта'))]),
      Row(children: [stat(Icons.school_rounded, C.p, '${save.lessons}', tr('уроков')), stat(Icons.verified_rounded, C.green, '${save.perfect}', tr('без ошибок'))]),
      Row(children: [stat(Icons.whatshot_rounded, C.red, '${save.bestStreak}', tr('лучшая серия')), stat(Icons.diamond_rounded, const Color(0xFF3AA0FF), '${save.gems}', tr('кристаллов'))]),
      const SizedBox(height: 18),
      Text(tr('Настройки'), style: tx(20, w: FontWeight.w900)),
      const SizedBox(height: 8),
      Text(tr('Язык'), style: tx(17, w: FontWeight.w800)),
      const SizedBox(height: 8),
      const Align(alignment: Alignment.centerLeft, child: LangPicker()),
      const SizedBox(height: 4),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: save.sound,
        activeThumbColor: C.p,
        title: Text(tr('Звуки'), style: tx(17, w: FontWeight.w800)),
        onChanged: (v) {
          setState(() => save.sound = sfx.on = v);
          save.store();
        },
      ),
      Row(children: [
        Expanded(child: Text(tr('Цель на день'), style: tx(17, w: FontWeight.w800))),
        for (final g in const [10, 20, 30, 50])
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: ChoiceChip(
              label: Text('$g', style: tx(15, w: FontWeight.w900, color: save.dailyGoal == g ? Colors.white : C.ink)),
              selected: save.dailyGoal == g,
              selectedColor: C.p,
              showCheckmark: false,
              onSelected: (_) {
                setState(() => save.dailyGoal = g);
                save.store();
                widget.onChange();
              },
            ),
          ),
      ]),
      const SizedBox(height: 22),
      if (!save.signedIn)
        BigButton(tr('Войти или создать аккаунт'), onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
          widget.onChange();
          if (mounted) setState(() {});
        })
      else
        BigButton(tr('Выйти из аккаунта'), color: Colors.white, edge: C.line, textColor: C.red, onTap: () async {
          await signOut();
          widget.onChange();
          if (mounted) setState(() {});
        }),
      const SizedBox(height: 20),
      Text(tr('Arithmetix {v} · Карэн учит ментальной арифметике', {'v': appVersion}), textAlign: TextAlign.center, style: tx(13, w: FontWeight.w700, color: C.mut)),
    ]);
  }
}

// ---------- sign in / sign up ----------
class AuthScreen extends StatefulWidget {
  final bool login;
  const AuthScreen({super.key, this.login = false});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool login = widget.login;
  final email = TextEditingController(), pass = TextEditingController();
  late final name = TextEditingController(text: save.name);
  bool busy = false;
  String? error, info;

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = info = null;
    });
    try {
      if (login) {
        await signIn(email.text.trim(), pass.text);
        if (mounted) Navigator.pop(context, true);
      } else {
        final ok = await signUp(email.text.trim(), pass.text, name.text.trim());
        if (ok) {
          if (mounted) Navigator.pop(context, true);
        } else {
          setState(() {
            info = tr('Мы отправили письмо на {e}. Нажми на ссылку в письме — откроется сайт Arithmetix, и ты сразу войдёшь. В приложении на телефоне после этого просто войди с почтой и паролем.', {'e': email.text.trim()});
            login = true;
          });
        }
      }
    } on CloudError catch (e) {
      setState(() => error = e.message);
    } catch (_) {
      setState(() => error = tr('Нет связи. Проверь интернет и попробуй ещё раз'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration _dec(String h) => InputDecoration(hintText: h, filled: true, fillColor: C.light, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none));

  @override
  Widget build(BuildContext context) {
    final valid = email.text.contains('@') && pass.text.length >= 6 && (login || name.text.trim().length >= 2);
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, elevation: 0, iconTheme: const IconThemeData(color: C.mut)),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(22), children: [
          KarenSays(login ? tr('С возвращением! Введи почту и пароль.') : tr('Создадим аккаунт: прогресс сохранится, и ты попадёшь в лигу.'), mood: Mood.wave),
          const SizedBox(height: 22),
          if (!login) ...[
            TextField(controller: name, maxLength: 16, style: tx(18), decoration: _dec(tr('Имя в лиге')), onChanged: (_) => setState(() {})),
            const SizedBox(height: 4),
          ],
          TextField(controller: email, keyboardType: TextInputType.emailAddress, autocorrect: false, style: tx(18), decoration: _dec(tr('Почта')), onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          TextField(controller: pass, obscureText: true, style: tx(18), decoration: _dec(tr('Пароль (минимум 6 символов)')), onChanged: (_) => setState(() {})),
          const SizedBox(height: 16),
          if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(error!, style: tx(15, w: FontWeight.w800, color: C.red))),
          if (info != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(info!, style: tx(15, w: FontWeight.w800, color: C.greenD))),
          busy ? const Center(child: CircularProgressIndicator(color: C.p)) : BigButton(login ? tr('Войти') : tr('Создать аккаунт'), onTap: valid ? submit : null),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(() {
              login = !login;
              error = null;
            }),
            child: Text(login ? tr('НЕТ АККАУНТА? СОЗДАТЬ') : tr('УЖЕ ЕСТЬ АККАУНТ? ВОЙТИ'), style: tx(15, w: FontWeight.w900, color: C.p)),
          ),
        ]),
      ),
    );
  }
}
