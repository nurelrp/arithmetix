// Progress kept on the device (and copied to the cloud when signed in): lessons, XP, streak, hearts, gems,
// mistakes to review, daily quests, the shop and records.
import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

const maxHearts = 5;
const heartMinutes = 30; // one heart comes back every 30 minutes
const maxFreezes = 2;

// Days and weeks are counted in Bishkek time, so the league week is the same for everyone.
DateTime bishkekNow() => DateTime.now().toUtc().add(const Duration(hours: 6));
String dayKey([DateTime? d]) => (d ?? bishkekNow()).toIso8601String().substring(0, 10);
String weekKey() {
  final n = bishkekNow();
  return dayKey(DateTime.utc(n.year, n.month, n.day).subtract(Duration(days: n.weekday - 1)));
}

// The day's three quests (see quests.dart for what each id means): one about lessons or XP, two others.
List<int> pickQuests(String day, {required bool hasMistakes}) {
  final r = math.Random(int.parse(day.replaceAll('-', '')));
  final first = [0, 1, 2, 3][r.nextInt(4)];
  final rest = [4, r.nextBool() ? 5 : 6, if (hasMistakes) 7]..shuffle(r); // one «Молния» quest a day at most
  return [first, rest[0], rest[1]];
}

class Save {
  Set<String> done = {};
  int xp = 0, gems = 0, streak = 0, bestStreak = 0, hearts = maxHearts, dailyGoal = 20, lessons = 0, perfect = 0;
  int weekXp = 0, todayXp = 0;
  String week = '', today = '', lastDay = '';
  int heartsAt = 0; // ms when the next heart started to refill
  bool sound = true, onboarded = false;
  String name = '';
  int avatar = 0; // one of Karen's ten friends (avatars.dart)
  int acc = -1; // the accessory worn on the avatar (shop.dart), -1 none
  Set<int> owned = {}; // accessories bought
  int freezes = 0; // streak freezes: a missed day uses one instead of breaking the streak
  int freezeUsed = 0; // days saved by freezes, not yet shown to the player
  List<Map<String, dynamic>> mistakes = []; // «Работа над ошибками» (mistakes.dart)
  int fixed = 0, blitzBest = 0, blitzGames = 0;
  // daily quests: picked when a day starts, counters reset at midnight
  List<int> quests = [];
  Set<int> claimed = {};
  int qLessons = 0, qPerfect = 0, qBlitz = 0, qBlitzBest = 0, qFixed = 0;
  Set<String> achSeen = {}; // achievements already announced
  // flash trainer (trainer.dart): how many numbers, digits, ms per number, with minus
  int flashN = 5, flashDigits = 1, flashMs = 1000, flashRight = 0;
  bool flashMinus = false;
  Set<String> certs = {}; // units whose certificate was already shown (certificate.dart)
  String lang = ''; // ru / ky / en; empty until chosen (device setting, not synced)
  bool dark = false; // dark theme (device setting, not synced)
  int tier = -1; // league tier from the server (-1: not known yet); kept with the account
  String code = ''; // friend code from the server
  bool speak = true; // Karen reads the flash numbers aloud
  bool remind = false; // evening reminder (Android)
  int remindAt = 19 * 60; // minutes after midnight
  // account
  String access = '', refresh = '', userId = '', email = '';
  int expiresAt = 0;
  int updated = 0; // ms of the last change, newest copy wins when syncing

  SharedPreferences? _p;

  // Several pupils on one phone: every profile is its own saved copy; arx.v1 is the first one.
  String key = 'arx.v1';

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    key = _p!.getString('arx.cur') ?? 'arx.v1';
    if (!profileKeys.contains(key)) key = 'arx.v1';
    final s = _p!.getString(key);
    if (s != null) fromJson(jsonDecode(s) as Map<String, dynamic>, withAccount: true);
    tick();
  }

  List<String> get profileKeys => [...(_p?.getStringList('arx.list') ?? const ['arx.v1'])];

  /// Name and avatar of a saved profile, for the profile switcher.
  ({String name, int avatar, int acc}) peek(String k) {
    final s = _p?.getString(k);
    final j = s == null ? const <String, dynamic>{} : jsonDecode(s) as Map<String, dynamic>;
    return (name: '${j['name'] ?? ''}', avatar: ((j['avatar'] as num?)?.toInt() ?? 0).clamp(0, 9), acc: (j['acc'] as num?)?.toInt() ?? -1);
  }

  /// Saves this pupil and opens another one; the language and the theme stay as they are on this phone.
  Future<void> switchTo(String k) async {
    await store(touch: false);
    final l = lang, d = dark, s0 = sound;
    key = k;
    await _p!.setString('arx.cur', k);
    final s = _p!.getString(k);
    fromJson(s == null ? <String, dynamic>{} : jsonDecode(s) as Map<String, dynamic>, withAccount: true);
    lang = l;
    dark = d;
    if (s == null) sound = s0;
    tick();
    await store(touch: false);
  }

  Future<void> addProfile() async {
    final list = profileKeys;
    final k = 'arx.p${DateTime.now().millisecondsSinceEpoch}';
    await _p!.setStringList('arx.list', [...list, k]);
    await switchTo(k);
  }

  Future<void> removeProfile(String k) async {
    if (k == key || k == 'arx.v1') return;
    await _p!.setStringList('arx.list', profileKeys.where((x) => x != k).toList());
    await _p!.remove(k);
  }

  Map<String, dynamic> toJson({bool withAccount = true}) => {
        'done': done.toList(),
        'xp': xp, 'gems': gems, 'streak': streak, 'bestStreak': bestStreak, 'hearts': hearts, 'heartsAt': heartsAt,
        'dailyGoal': dailyGoal, 'lessons': lessons, 'perfect': perfect, 'weekXp': weekXp, 'week': week,
        'todayXp': todayXp, 'today': today, 'lastDay': lastDay, 'sound': sound, 'onboarded': onboarded, 'name': name, 'avatar': avatar, 'updated': updated,
        'acc': acc, 'owned': owned.toList(), 'freezes': freezes, 'freezeUsed': freezeUsed,
        'mistakes': mistakes, 'fixed': fixed, 'blitzBest': blitzBest, 'blitzGames': blitzGames,
        'quests': quests, 'claimed': claimed.toList(), 'qLessons': qLessons, 'qPerfect': qPerfect, 'qBlitz': qBlitz, 'qBlitzBest': qBlitzBest, 'qFixed': qFixed,
        'achSeen': achSeen.toList(),
        'flashN': flashN, 'flashDigits': flashDigits, 'flashMs': flashMs, 'flashRight': flashRight, 'flashMinus': flashMinus, 'certs': certs.toList(),
        if (withAccount) ...{'dark': dark, 'tier': tier, 'code': code, 'speak': speak, 'remind': remind, 'remindAt': remindAt, 'lang': lang, 'access': access, 'refresh': refresh, 'userId': userId, 'email': email, 'expiresAt': expiresAt},
      };

  void fromJson(Map<String, dynamic> j, {bool withAccount = false}) {
    int i(String k, [int d = 0]) => (j[k] as num?)?.toInt() ?? d;
    String s(String k) => (j[k] as String?) ?? '';
    List<dynamic> l(String k) => (j[k] as List?) ?? const [];
    Set<int> ints(String k) => {...l(k).map((e) => (e as num).toInt())};
    done = {...l('done').map((e) => '$e')};
    xp = i('xp');
    gems = i('gems');
    streak = i('streak');
    bestStreak = i('bestStreak');
    hearts = i('hearts', maxHearts);
    heartsAt = i('heartsAt');
    dailyGoal = i('dailyGoal', 20);
    lessons = i('lessons');
    perfect = i('perfect');
    weekXp = i('weekXp');
    week = s('week');
    todayXp = i('todayXp');
    today = s('today');
    lastDay = s('lastDay');
    sound = j['sound'] as bool? ?? true;
    onboarded = j['onboarded'] as bool? ?? false;
    name = s('name');
    avatar = i('avatar').clamp(0, 9);
    acc = i('acc', -1);
    owned = ints('owned');
    freezes = i('freezes').clamp(0, maxFreezes);
    freezeUsed = i('freezeUsed');
    mistakes = [for (final m in l('mistakes')) Map<String, dynamic>.from(m as Map)];
    fixed = i('fixed');
    blitzBest = i('blitzBest');
    blitzGames = i('blitzGames');
    quests = [...ints('quests')];
    claimed = ints('claimed');
    qLessons = i('qLessons');
    qPerfect = i('qPerfect');
    qBlitz = i('qBlitz');
    qBlitzBest = i('qBlitzBest');
    qFixed = i('qFixed');
    achSeen = {...l('achSeen').map((e) => '$e')};
    flashN = i('flashN', 5).clamp(3, 15);
    flashDigits = i('flashDigits', 1).clamp(1, 3);
    flashMs = i('flashMs', 1000).clamp(300, 3000);
    flashRight = i('flashRight');
    flashMinus = j['flashMinus'] as bool? ?? false;
    certs = {...l('certs').map((e) => '$e')};
    updated = i('updated');
    if (withAccount) {
      dark = j['dark'] as bool? ?? false;
      tier = i('tier', -1);
      code = s('code');
      speak = j['speak'] as bool? ?? true;
      remind = j['remind'] as bool? ?? false;
      remindAt = i('remindAt', 19 * 60);
      lang = s('lang');
      access = s('access');
      refresh = s('refresh');
      userId = s('userId');
      email = s('email');
      expiresAt = i('expiresAt');
    }
  }

  Future<void> store({bool touch = true}) async {
    if (touch) updated = DateTime.now().millisecondsSinceEpoch;
    await _p?.setString(key, jsonEncode(toJson()));
  }

  // New day / new week / hearts refill.
  void tick() {
    final d = dayKey(), w = weekKey();
    if (today != d) {
      today = d;
      todayXp = 0;
      qLessons = qPerfect = qBlitz = qBlitzBest = qFixed = 0;
      claimed = {};
      quests = pickQuests(d, hasMistakes: mistakes.isNotEmpty);
    }
    if (quests.length != 3) quests = pickQuests(d, hasMistakes: mistakes.isNotEmpty);
    if (week != w) {
      week = w;
      weekXp = 0;
    }
    // missed days: each one uses a freeze; without enough freezes the streak starts over
    final y = dayKey(bishkekNow().subtract(const Duration(days: 1)));
    if (lastDay.isNotEmpty && lastDay != d && lastDay != y) {
      final missed = DateTime.parse(y).difference(DateTime.parse(lastDay)).inDays;
      if (streak > 0 && missed > 0 && freezes >= missed) {
        freezes -= missed;
        freezeUsed += missed;
        lastDay = y;
      } else {
        streak = 0;
      }
    }
    if (hearts < maxHearts) {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (heartsAt == 0) heartsAt = now;
      final gained = (now - heartsAt) ~/ (heartMinutes * 60000);
      if (gained > 0) {
        hearts = (hearts + gained).clamp(0, maxHearts);
        heartsAt = hearts >= maxHearts ? 0 : heartsAt + gained * heartMinutes * 60000;
      }
    } else {
      heartsAt = 0;
    }
  }

  Duration get nextHeart {
    if (hearts >= maxHearts || heartsAt == 0) return Duration.zero;
    final left = heartsAt + heartMinutes * 60000 - DateTime.now().millisecondsSinceEpoch;
    return Duration(milliseconds: left.clamp(0, heartMinutes * 60000));
  }

  void loseHeart() {
    if (hearts <= 0) return;
    if (hearts == maxHearts) heartsAt = DateTime.now().millisecondsSinceEpoch;
    hearts--;
  }

  // A course lesson is finished. Returns true when it started or extended today's streak.
  bool finish(String id, int gotXp, {required bool flawless, int gotGems = 5}) {
    tick();
    done.add(id);
    lessons++;
    qLessons++;
    if (flawless) {
      perfect++;
      qPerfect++;
    }
    return earn(gotXp, gotGems: gotGems);
  }

  // XP and gems from any practice (a lesson, the review, «Молния»). Practice keeps the streak going too.
  bool earn(int gotXp, {int gotGems = 0}) {
    tick();
    xp += gotXp;
    weekXp += gotXp;
    todayXp += gotXp;
    gems += gotGems;
    final d = dayKey();
    var extended = false;
    if (lastDay != d) {
      streak++;
      extended = true;
      lastDay = d;
    }
    if (streak > bestStreak) bestStreak = streak;
    return extended;
  }

  bool get signedIn => access.isNotEmpty && userId.isNotEmpty;
  int get level => 1 + (xp ~/ 200);
}

final save = Save();
