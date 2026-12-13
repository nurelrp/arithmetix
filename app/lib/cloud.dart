// Accounts, progress sync and the weekly league through Supabase (REST, public key only).
// Tables and their row-level rules are in supabase/schema.sql: everyone may read names and weekly XP,
// but only the signed-in owner may change their own rows.
import 'dart:async';
import 'dart:convert';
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
    final metaName = '${(u['user_metadata'] as Map?)?['name'] ?? ''}'.trim();
    if (save.name.isEmpty && metaName.length >= 2) save.name = metaName;
    save.onboarded = true;
    await save.store(touch: false);
    await pullAndMerge();
    return '';
  } catch (_) {
    return tr('Нет связи. Проверь интернет и войди с почтой и паролем.');
  }
}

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
  await pushAll();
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
  await http
      .post(Uri.parse('$_url/rest/v1/arx_progress'), headers: _h(auth: true, extra: up), body: jsonEncode({'id': save.userId, 'data': save.toJson(withAccount: false)}))
      .timeout(_t);
}

/// After signing in: the newer copy wins; finished lessons from both are kept.
Future<void> pullAndMerge() async {
  if (!await _fresh()) return;
  final r = await http.get(Uri.parse('$_url/rest/v1/arx_progress?select=data&id=eq.${save.userId}'), headers: _h(auth: true)).timeout(_t);
  if (r.statusCode == 200) {
    final rows = _body(r) as List;
    if (rows.isNotEmpty) {
      final remote = (rows.first as Map)['data'] as Map<String, dynamic>;
      final rUpdated = (remote['updated'] as num?)?.toInt() ?? 0;
      final localDone = {...save.done};
      if (rUpdated > save.updated) {
        save.fromJson(remote);
        save.done.addAll(localDone);
      } else {
        save.done.addAll({...((remote['done'] as List?) ?? []).map((e) => '$e')});
      }
    }
  }
  final p = await http.get(Uri.parse('$_url/rest/v1/arx_profiles?select=name&id=eq.${save.userId}'), headers: _h(auth: true)).timeout(_t);
  if (p.statusCode == 200 && (_body(p) as List).isNotEmpty && save.name.isEmpty) save.name = '${((_body(p) as List).first as Map)['name']}';
  save.tick();
  await save.store(touch: false);
  await pushAll();
}

/// Quiet background sync after a lesson; errors are ignored (the next sync catches up).
void syncSoon() {
  if (!save.signedIn) return;
  unawaited(pushAll().catchError((_) {}));
}

class LeagueRow {
  final String id, name;
  final int xp;
  final int? avatar; // null when the player has none (or the column is not there yet)
  LeagueRow(this.id, this.name, this.xp, [this.avatar]);
}

Future<List<LeagueRow>> league() async {
  save.tick();
  Future<http.Response> get(String cols) => http
      .get(Uri.parse('$_url/rest/v1/arx_profiles?select=$cols&week=eq.${save.week}&week_xp=gt.0&order=week_xp.desc&limit=30'), headers: _h(auth: save.signedIn))
      .timeout(_t);
  var r = await get('id,name,week_xp,avatar');
  if (r.statusCode == 400 && r.body.contains('avatar')) r = await get('id,name,week_xp');
  if (r.statusCode != 200) throw CloudError(tr('Нет связи с лигой ({c})', {'c': r.statusCode}));
  return [for (final x in _body(r) as List) LeagueRow('${x['id']}', '${x['name']}', (x['week_xp'] as num).toInt(), (x['avatar'] as num?)?.toInt())];
}
