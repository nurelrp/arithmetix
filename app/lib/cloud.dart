// Accounts, progress sync and the weekly league through Supabase (REST, public key only).
// Tables and their row-level rules are in supabase/schema.sql: everyone may read names and weekly XP,
// but only the signed-in owner may change their own rows.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http/http.dart' as http;
import 'i18n.dart';
import 'save.dart';

const _url = 'https://fjlcgcxkbuggcvltvgcn.supabase.co';
const _key = 'sb_publishable_p96mfNW9ZhmDIvI-o-AnUQ_uJuk_hom'; // public key: row level security guards the tables
const _t = Duration(seconds: 15);
// The confirmation email links here; the address must be in Supabase → Authentication → URL Configuration → Redirect URLs.
const siteUrl = 'https://arithmetix-phi.vercel.app/';

class CloudError implements Exception {
  final String message;
  CloudError(this.message);
  @override
  String toString() => message;
}

Map<String, String> _h({bool auth = false, Map<String, String> extra = const {}}) => {
      'apikey': _key,
      'Content-Type': 'application/json',
      if (auth && save.access.isNotEmpty) 'Authorization': 'Bearer ${save.access}',
      ...extra,
    };

dynamic _body(http.Response r) => r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));

String _authMessage(http.Response r) {
  final b = (_body(r) as Map?) ?? {};
  final m = '${b['msg'] ?? b['error_description'] ?? b['message'] ?? b['error'] ?? ''}'.toLowerCase();
  if (m.contains('invalid login')) return tr('Неверная почта или пароль');
  if (m.contains('already registered') || m.contains('already exists')) return tr('Эта почта уже зарегистрирована — войдите');
  if (m.contains('not confirmed')) return tr('Подтвердите почту: мы отправили письмо со ссылкой');
  if (m.contains('password')) return tr('Пароль слишком простой: нужно минимум 6 символов');
  if (m.contains('email')) return tr('Проверьте адрес почты');
  if (m.contains('rate') || r.statusCode == 429) return tr('Слишком много попыток, подождите минуту');
  return tr('Не получилось ({c}). Попробуйте ещё раз', {'c': r.statusCode});
}

void _takeSession(Map b) {
  save.access = '${b['access_token']}';
  save.refresh = '${b['refresh_token']}';
  save.expiresAt = DateTime.now().millisecondsSinceEpoch + ((b['expires_in'] as num?)?.toInt() ?? 3600) * 1000;
  final u = b['user'] as Map?;
  save.userId = '${u?['id'] ?? ''}';
  save.email = '${u?['email'] ?? ''}';
}

/// The link from the confirmation email opens the site with the session in the address
/// (#access_token=…&refresh_token=…). Returns null when the address has no link data,
/// '' when signed in, or a message when the link is broken or expired.
Future<String?> sessionFromLink(String fragment) async {
  if (!fragment.contains('access_token=') && !fragment.contains('error')) return null;
  final q = Uri.splitQueryString(fragment);
  if (q['access_token'] == null) {
    final e = q['error_code'] ?? q['error_description'] ?? '';
    return e.contains('expired') ? tr('Ссылка из письма устарела. Войди с почтой и паролем — мы пришлём новое письмо при необходимости.') : tr('Ссылка из письма не сработала. Войди с почтой и паролем.');
  }
  try {
    final r = await http.get(Uri.parse('$_url/auth/v1/user'), headers: {'apikey': _key, 'Authorization': 'Bearer ${q['access_token']}'}).timeout(_t);
    if (r.statusCode != 200) return tr('Ссылка из письма не сработала. Войди с почтой и паролем.');
    final u = _body(r) as Map;
    _takeSession({'access_token': q['access_token'], 'refresh_token': q['refresh_token'], 'expires_in': int.tryParse('${q['expires_in']}') ?? 3600, 'user': u});
    final meta = (u['user_metadata'] as Map?) ?? const {};
    var metaName = '${meta['name'] ?? meta['full_name'] ?? ''}'.trim(); // Google gives the full name
    if (metaName.length > 16) metaName = metaName.split(' ').first;
    if (metaName.length > 16) metaName = metaName.substring(0, 16);
    if (save.name.isEmpty && metaName.length >= 2) save.name = metaName;
    save.onboarded = true;
    await save.store(touch: false);
    await pullAndMerge();
    if (q['type'] == 'recovery') passwordRecovery.value = true; // the link from «Забыли пароль?»: ask for a new one
    return '';
  } catch (_) {
    return tr('Нет связи. Проверь интернет и войди с почтой и паролем.');
  }
}

/// Set when the player came from the password reset email; the app then asks for a new password.
final passwordRecovery = ValueNotifier<bool>(false);

/// «Забыли пароль?»: Supabase sends an email whose link opens the site, signed in, to set a new password.
Future<void> sendPasswordReset(String email) async {
  final r = await http
      .post(Uri.parse('$_url/auth/v1/recover?redirect_to=${Uri.encodeComponent(siteUrl)}'), headers: _h(), body: jsonEncode({'email': email}))
      .timeout(_t);
  if (r.statusCode >= 300) throw CloudError(_authMessage(r));
}

Future<void> setNewPassword(String password) async {
  if (!await _fresh()) throw CloudError(tr('Ссылка из письма устарела. Попроси новое письмо.'));
  final r = await http.put(Uri.parse('$_url/auth/v1/user'), headers: _h(auth: true), body: jsonEncode({'password': password})).timeout(_t);
  if (r.statusCode >= 300) throw CloudError(_authMessage(r));
}

// ---------- «Продолжить с Google» ----------
// Google signs in through Supabase in the browser and comes back with the session in the address:
// on the site to the site itself, in the Android app to arithmetix://login (the app catches that link).
const appRedirect = 'arithmetix://login';
bool? _google;

/// Whether Google is switched on in Supabase (Authentication → Sign In / Providers). Until then the button is hidden.
Future<bool> googleEnabled() async {
  if (_google != null) return _google!;
  try {
    final r = await http.get(Uri.parse('$_url/auth/v1/settings'), headers: _h()).timeout(const Duration(seconds: 8));
    _google = r.statusCode == 200 && ((_body(r) as Map)['external'] as Map?)?['google'] == true;
  } catch (_) {
    return false; // offline: ask again next time
  }
  return _google!;
}

Uri googleUrl({required bool web}) => Uri.parse('$_url/auth/v1/authorize?provider=google&redirect_to=${Uri.encodeComponent(web ? siteUrl : appRedirect)}');

/// Returns true when signed in right away, false when the email must be confirmed first.
Future<bool> signUp(String email, String password, String name) async {
  final r = await http
      .post(Uri.parse('$_url/auth/v1/signup?redirect_to=${Uri.encodeComponent(siteUrl)}'), headers: _h(), body: jsonEncode({'email': email, 'password': password, 'data': {'name': name}}))
      .timeout(_t);
  if (r.statusCode >= 300) throw CloudError(_authMessage(r));
  final b = _body(r) as Map;
  if (b['access_token'] == null) return false;
  _takeSession(b);
  save.name = name;
  await save.store();
  await _tryPush();
  return true;
}

Future<void> signIn(String email, String password) async {
  final r = await http.post(Uri.parse('$_url/auth/v1/token?grant_type=password'), headers: _h(), body: jsonEncode({'email': email, 'password': password})).timeout(_t);
  if (r.statusCode >= 300) throw CloudError(_authMessage(r));
  _takeSession(_body(r) as Map);
  await save.store(touch: false);
  await pullAndMerge();
}

Future<void> signOut() async {
  try {
    await http.post(Uri.parse('$_url/auth/v1/logout'), headers: _h(auth: true)).timeout(_t);
  } catch (_) {}
  save.access = save.refresh = save.userId = save.email = '';
  save.expiresAt = 0;
  await save.store(touch: false);
}

Future<bool> _fresh() async {
  if (!save.signedIn) return false;
  if (DateTime.now().millisecondsSinceEpoch < save.expiresAt - 60000) return true;
  try {
    final r = await http.post(Uri.parse('$_url/auth/v1/token?grant_type=refresh_token'), headers: _h(), body: jsonEncode({'refresh_token': save.refresh})).timeout(_t);
    if (r.statusCode >= 400 && r.statusCode < 500) {
      // the session is no longer valid (e.g. the password changed): sign out here so the profile asks to sign in again
      save.access = save.refresh = save.userId = '';
      save.expiresAt = 0;
      await save.store(touch: false);
      syncFailed.value = true;
      return false;
    }
    if (r.statusCode >= 300) return false;
    _takeSession(_body(r) as Map);
    await save.store(touch: false);
    return true;
  } catch (_) {
    return false;
  }
}

/// Sends the public profile (name, weekly XP) and the private progress copy.
Future<void> pushAll() async {
  if (!await _fresh()) return;
  save.tick();
  final up = {'Prefer': 'resolution=merge-duplicates,return=minimal'};
  final prof = {'id': save.userId, 'name': save.name.isEmpty ? tr('Ученик') : save.name, 'week': save.week, 'week_xp': save.weekXp, 'xp': save.xp, 'streak': save.streak};
  var r = await http.post(Uri.parse('$_url/rest/v1/arx_profiles'), headers: _h(auth: true, extra: up), body: jsonEncode({...prof, 'avatar': save.avatar})).timeout(_t);
  // the avatar column is added by supabase/avatar.sql; until then the profile is sent without it
  if (r.statusCode >= 400 && r.body.contains('avatar')) {
    r = await http.post(Uri.parse('$_url/rest/v1/arx_profiles'), headers: _h(auth: true, extra: up), body: jsonEncode(prof)).timeout(_t);
  }
  final pr = await http
      .post(Uri.parse('$_url/rest/v1/arx_progress'), headers: _h(auth: true, extra: up), body: jsonEncode({'id': save.userId, 'data': save.toJson(withAccount: false)}))
      .timeout(_t);
  if (r.statusCode >= 300 || pr.statusCode >= 300) throw CloudError(tr('Не удалось сохранить прогресс ({c})', {'c': r.statusCode >= 300 ? r.statusCode : pr.statusCode}));
  lastSync.value = DateTime.now();
  syncFailed.value = false;
}

/// When progress last reached the cloud in this session (null: not yet).
final lastSync = ValueNotifier<DateTime?>(null);

/// Joins the cloud copy into this device's progress. The newer copy gives the settings, and nothing earned is lost:
/// lessons, purchases and mistakes from both copies are kept, and every counter takes the larger value.
void mergeProgress(Save s, Map<String, dynamic> remote) {
  final r = Save()..fromJson(remote);
  final newer = r.updated > s.updated;
  int mx(int a, int b) => a > b ? a : b;
  final keep = (
    done: {...s.done, ...r.done},
    owned: {...s.owned, ...r.owned},
    xp: mx(s.xp, r.xp), gems: mx(s.gems, r.gems), lessons: mx(s.lessons, r.lessons), perfect: mx(s.perfect, r.perfect),
    best: mx(s.bestStreak, r.bestStreak), fixed: mx(s.fixed, r.fixed), blitz: mx(s.blitzBest, r.blitzBest), games: mx(s.blitzGames, r.blitzGames),
    // the streak, weekly and daily XP count only while they are current
    streak: s.lastDay == r.lastDay ? mx(s.streak, r.streak) : (s.lastDay.compareTo(r.lastDay) > 0 ? s.streak : r.streak),
    lastDay: s.lastDay.compareTo(r.lastDay) > 0 ? s.lastDay : r.lastDay,
    weekXp: s.week == r.week ? mx(s.weekXp, r.weekXp) : (s.week.compareTo(r.week) > 0 ? s.weekXp : r.weekXp),
    week: s.week.compareTo(r.week) > 0 ? s.week : r.week,
    mistakes: [...s.mistakes, for (final m in r.mistakes) if (!s.mistakes.any((x) => x['key'] == m['key'])) m],
    achSeen: {...s.achSeen, ...r.achSeen},
    certs: {...s.certs, ...r.certs},
    flashRight: mx(s.flashRight, r.flashRight),
    name: s.name, avatar: s.avatar,
  );
  if (newer) s.fromJson(remote); // account fields stay: fromJson does not touch them by default
  s
    ..done = keep.done
    ..owned = keep.owned
    ..xp = keep.xp
    ..gems = keep.gems
    ..lessons = keep.lessons
    ..perfect = keep.perfect
    ..bestStreak = keep.best
    ..fixed = keep.fixed
    ..blitzBest = keep.blitz
    ..blitzGames = keep.games
    ..streak = keep.streak
    ..lastDay = keep.lastDay
    ..weekXp = keep.weekXp
    ..week = keep.week
    ..mistakes = keep.mistakes.take(40).toList()
    ..achSeen = keep.achSeen
    ..certs = keep.certs
    ..flashRight = keep.flashRight;
  if (s.name.isEmpty) s.name = keep.name;
  if (s.bestStreak < s.streak) s.bestStreak = s.streak;
}

/// After signing in: the cloud copy is joined with this device's progress, then both are the same.
Future<void> pullAndMerge() async {
  if (!await _fresh()) return;
  final r = await http.get(Uri.parse('$_url/rest/v1/arx_progress?select=data&id=eq.${save.userId}'), headers: _h(auth: true)).timeout(_t);
  if (r.statusCode == 200) {
    final rows = _body(r) as List;
    if (rows.isNotEmpty) {
      mergeProgress(save, (rows.first as Map)['data'] as Map<String, dynamic>);
    }
  }
  final p = await http.get(Uri.parse('$_url/rest/v1/arx_profiles?select=name&id=eq.${save.userId}'), headers: _h(auth: true)).timeout(_t);
  if (p.statusCode == 200 && (_body(p) as List).isNotEmpty && save.name.isEmpty) save.name = '${((_body(p) as List).first as Map)['name']}';
  save.tick();
  await save.store(touch: false);
  await _tryPush();
}

// Sign-in itself has worked; a failed upload is shown in the profile and retried after the next lesson.
Future<void> _tryPush() async {
  try {
    await pushAll();
  } catch (_) {
    syncFailed.value = true;
  }
}

final syncFailed = ValueNotifier<bool>(false);

/// Quiet background sync after a lesson; errors are ignored (the next sync catches up).
void syncSoon() {
  if (!save.signedIn) return;
  unawaited(_tryPush());
}

class LeagueRow {
  final String id, name;
  final int xp;
  final int? avatar; // null when the player has none (or the column is not there yet)
  LeagueRow(this.id, this.name, this.xp, [this.avatar]);
}

/// This week's league. With a tier (from supabase/social.sql) only the players of that tier.
Future<List<LeagueRow>> league({int? tier}) async {
  save.tick();
  Future<http.Response> get(String cols) => http
      .get(Uri.parse('$_url/rest/v1/arx_profiles?select=$cols&week=eq.${save.week}&week_xp=gt.0${tier == null ? '' : '&tier=eq.$tier'}&order=week_xp.desc&limit=30'), headers: _h(auth: save.signedIn))
      .timeout(_t);
  var r = await get('id,name,week_xp,avatar');
  if (r.statusCode == 400 && r.body.contains('avatar')) r = await get('id,name,week_xp');
  if (r.statusCode != 200) throw CloudError(tr('Нет связи с лигой ({c})', {'c': r.statusCode}));
  return [for (final x in _body(r) as List) LeagueRow('${x['id']}', '${x['name']}', (x['week_xp'] as num).toInt(), (x['avatar'] as num?)?.toInt())];
}

// ---------- signed-in requests for friends, duels and classes (social.dart) ----------
/// Thrown when the tables of supabase/social.sql are not there yet.
class NotReady extends CloudError {
  NotReady() : super(tr('Эта часть ещё настраивается. Загляни чуть позже!'));
}

/// A signed-in request to the database: a table path or `rpc/name`.
Future<http.Response> api(String method, String path, {Object? body, Map<String, String> extra = const {}}) async {
  if (!await _fresh()) throw CloudError(tr('Войди в аккаунт — это работает только с аккаунтом'));
  final u = Uri.parse('$_url/rest/v1/$path');
  final h = _h(auth: true, extra: extra);
  final b = body == null ? null : jsonEncode(body);
  final Future<http.Response> f = switch (method) {
    'GET' => http.get(u, headers: h),
    'POST' => http.post(u, headers: h, body: b),
    'PATCH' => http.patch(u, headers: h, body: b),
    _ => http.delete(u, headers: h),
  };
  final r = await f.timeout(_t);
  if (r.statusCode >= 300) {
    final t = r.body;
    if (r.statusCode == 404 || t.contains('does not exist') || t.contains('PGRST202') || t.contains('PGRST205') || t.contains('PGRST204')) throw NotReady();
    throw CloudError(tr('Не получилось ({c}). Попробуйте ещё раз', {'c': r.statusCode}));
  }
  return r;
}

dynamic jsonOf(http.Response r) => _body(r);
