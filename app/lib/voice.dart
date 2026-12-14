// Karen's voice and the evening reminder.
// Voice: in flash exercises Karen reads every number aloud (the phone's or browser's own speech engine).
// Reminder (Android): a notification at the chosen time on the next days, skipped today once you have practised.
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'i18n.dart';
import 'save.dart';

// ---------- voice ----------
FlutterTts? _tts;
String _ttsLang = '';

Future<FlutterTts> _voice() async {
  final t = _tts ??= FlutterTts();
  // Kyrgyz voices are rare: then Karen reads the numbers in Russian
  final want = lang == Lang.en ? 'en-US' : (lang == Lang.ky && await t.isLanguageAvailable('ky-KG') == true ? 'ky-KG' : 'ru-RU');
  if (want != _ttsLang) {
    _ttsLang = want;
    await t.setLanguage(want);
    await t.setSpeechRate(kIsWeb ? 1.25 : 0.6);
  }
  return t;
}

/// Reads one flash number: the first one as it is, the next ones with «плюс» or «минус».
Future<void> sayNumber(int n, {required bool first}) async {
  if (!save.speak) return;
  try {
    final t = await _voice();
    final en = _ttsLang.startsWith('en');
    final text = first ? '$n' : (n >= 0 ? '${en ? 'plus' : 'плюс'} $n' : '${en ? 'minus' : 'минус'} ${-n}');
    await t.stop();
    await t.speak(text);
  } catch (_) {
    // no speech engine on this device: the numbers are still shown
  }
}

Future<void> stopVoice() async {
  try {
    await _tts?.stop();
  } catch (_) {}
}

// ---------- reminder ----------
final _n = FlutterLocalNotificationsPlugin();
bool _ready = false;
const _ids = [100, 101, 102, 103, 104, 105, 106];

bool get remindSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<void> _init() async {
  if (_ready) return;
  tzdata.initializeTimeZones();
  try {
    tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
  } catch (_) {
    tz.setLocalLocation(tz.getLocation('Asia/Bishkek'));
  }
  await _n.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  _ready = true;
}

/// Asks Android for permission to show notifications. Returns false when the player said no.
Future<bool> askReminderPermission() async {
  if (!remindSupported) return false;
  await _init();
  return await _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? false;
}

/// Plans the reminders for the coming week again (on start, after practice, after a settings change).
Future<void> planReminders() async {
  if (!remindSupported) return;
  try {
    await _init();
    for (final id in _ids) {
      await _n.cancel(id: id);
    }
    if (!save.remind) return;
    save.tick();
    final now = tz.TZDateTime.now(tz.local);
    final details = NotificationDetails(android: AndroidNotificationDetails('reminders', tr('Напоминания'), channelDescription: tr('Вечернее напоминание позаниматься')));
    for (var i = 0; i < _ids.length; i++) {
      final d = now.add(Duration(days: i));
      final at = tz.TZDateTime(tz.local, d.year, d.month, d.day, save.remindAt ~/ 60, save.remindAt % 60);
      if (!at.isAfter(now)) continue;
      if (i == 0 && save.todayXp > 0) continue; // already practised today
      final keep = i <= 1 && save.streak > 0;
      await _n.zonedSchedule(
        id: _ids[i],
        scheduledDate: at,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: tr('Карэн ждёт тебя!'),
        body: keep ? tr('Серия {n} {d} — не прерывай её. Один урок займёт 5 минут.', {'n': save.streak, 'd': daysWord(save.streak)}) : tr('Пять минут счёта в уме — и голова скажет спасибо.'),
      );
    }
  } catch (_) {
    // reminders are a nice extra: a failure here must never stop the app
  }
}

String timeText(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
