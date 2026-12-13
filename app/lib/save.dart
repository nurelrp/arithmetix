// Progress kept on the device (and copied to the cloud when signed in): lessons, XP, streak, hearts, gems.
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

const maxHearts = 5;
const heartMinutes = 30; // one heart comes back every 30 minutes

// Days and weeks are counted in Bishkek time, so the league week is the same for everyone.
DateTime bishkekNow() => DateTime.now().toUtc().add(const Duration(hours: 6));
String dayKey([DateTime? d]) => (d ?? bishkekNow()).toIso8601String().substring(0, 10);
String weekKey() {
  final n = bishkekNow();
  return dayKey(DateTime.utc(n.year, n.month, n.day).subtract(Duration(days: n.weekday - 1)));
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
  String lang = ''; // ru / ky / en; empty until chosen (device setting, not synced)
  // account
  String access = '', refresh = '', userId = '', email = '';
  int expiresAt = 0;
  int updated = 0; // ms of the last change, newest copy wins when syncing

  SharedPreferences? _p;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final s = _p!.getString('arx.v1');
    if (s != null) fromJson(jsonDecode(s) as Map<String, dynamic>, withAccount: true);
    tick();
  }

  Map<String, dynamic> toJson({bool withAccount = true}) => {
        'done': done.toList(),
        'xp': xp, 'gems': gems, 'streak': streak, 'bestStreak': bestStreak, 'hearts': hearts, 'heartsAt': heartsAt,
        'dailyGoal': dailyGoal, 'lessons': lessons, 'perfect': perfect, 'weekXp': weekXp, 'week': week,
        'todayXp': todayXp, 'today': today, 'lastDay': lastDay, 'sound': sound, 'onboarded': onboarded, 'name': name, 'avatar': avatar, 'updated': updated,
        if (withAccount) ...{'lang': lang, 'access': access, 'refresh': refresh, 'userId': userId, 'email': email, 'expiresAt': expiresAt},
      };

  void fromJson(Map<String, dynamic> j, {bool withAccount = false}) {
    int i(String k, [int d = 0]) => (j[k] as num?)?.toInt() ?? d;
    String s(String k) => (j[k] as String?) ?? '';
    done = {...((j['done'] as List?) ?? []).map((e) => '$e')};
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
    updated = i('updated');
    if (withAccount) {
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
    await _p?.setString('arx.v1', jsonEncode(toJson()));
  }

  // New day / new week / hearts refill.
  void tick() {
    final d = dayKey(), w = weekKey();
    if (today != d) {
      today = d;
      todayXp = 0;
    }
    if (week != w) {
      week = w;
      weekXp = 0;
    }
    // streak breaks if the last lesson was before yesterday
    final y = dayKey(bishkekNow().subtract(const Duration(days: 1)));
    if (lastDay.isNotEmpty && lastDay != d && lastDay != y) streak = 0;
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

  // Returns true when this lesson started or extended today's streak.
  bool finish(String id, int gotXp, {required bool flawless, int gotGems = 5}) {
    tick();
    done.add(id);
    xp += gotXp;
    weekXp += gotXp;
    todayXp += gotXp;
    gems += gotGems;
    lessons++;
    if (flawless) perfect++;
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
