// Updates for the Android app installed from the APK: on start it asks GitHub for the latest release and, if it is
// newer, Karen offers to download it (Android never updates an APK by itself; the website is always fresh anyway).
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'i18n.dart';
import 'karen.dart';
import 'theme.dart';

const appVersion = '1.3.0'; // keep equal to the version in pubspec.yaml
const apkUrl = 'https://github.com/nurelrp/arithmetix/releases/latest/download/arithmetix.apk';
const _latest = 'https://api.github.com/repos/nurelrp/arithmetix/releases/latest';

/// true when version a (like "1.10.0" or "v1.10.0") is newer than b
bool isNewer(String a, String b) {
  List<int> p(String v) => [for (final x in v.replaceFirst(RegExp('^v'), '').split('.')) int.tryParse(x) ?? 0];
  final x = p(a), y = p(b);
  for (var i = 0; i < 3; i++) {
    final m = i < x.length ? x[i] : 0, n = i < y.length ? y[i] : 0;
    if (m != n) return m > n;
  }
  return false;
}

/// The newer version, or null (also on any network problem: the check is never in the way).
Future<String?> newerVersion() async {
  try {
    final r = await http.get(Uri.parse(_latest), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    final tag = '${(jsonDecode(r.body) as Map)['tag_name']}';
    return isNewer(tag, appVersion) ? tag.replaceFirst('v', '') : null;
  } catch (_) {
    return null;
  }
}

bool _asked = false; // once per app start

Future<void> checkForUpdate(BuildContext context) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || _asked) return;
  _asked = true;
  final v = await newerVersion();
  if (v == null || !context.mounted) return;
  await showUpdateDialog(context, v);
}

Future<void> showUpdateDialog(BuildContext context, String v) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Karen(size: 110, mood: Mood.cheer),
        const SizedBox(height: 12),
        Text(tr('Вышла новая версия {v}!', {'v': v}), textAlign: TextAlign.center, style: tx(22, w: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(tr('Нажми «Обновить»: файл скачается, потом открой его и нажми «Установить». Прогресс сохранится.'), textAlign: TextAlign.center, style: tx(15, w: FontWeight.w700, color: C.mut, h: 1.35)),
        const SizedBox(height: 18),
        BigButton(tr('Обновить'), onTap: () {
          Navigator.pop(c);
          launchUrl(Uri.parse(apkUrl), mode: LaunchMode.externalApplication);
        }),
        TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('ПОЗЖЕ'), style: tx(15, w: FontWeight.w900, color: C.mut))),
      ]),
    ),
  );
