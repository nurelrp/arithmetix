// The 1.5 screens lay out on a phone in all three languages and in both themes (no overflow errors).
// With --update-goldens it also writes pictures to test/shots/ for a look by eye.
import 'dart:io';
import 'package:arithmetix/certificate.dart';
import 'package:arithmetix/course.dart';
import 'package:arithmetix/i18n.dart';
import 'package:arithmetix/main.dart';
import 'package:arithmetix/save.dart';
import 'package:arithmetix/tasks_tab.dart';
import 'package:arithmetix/theme.dart';
import 'package:arithmetix/trainer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _font(String family, String path) async {
  final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

Future<void> shot(WidgetTester t, Widget w, String name) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Nunito', brightness: C.dark ? Brightness.dark : Brightness.light, colorScheme: ColorScheme.fromSeed(seedColor: C.p, brightness: C.dark ? Brightness.dark : Brightness.light), scaffoldBackgroundColor: C.bg, canvasColor: C.bg),
    home: Scaffold(body: SafeArea(child: w)),
  ));
  await t.pump(const Duration(milliseconds: 400));
  if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
}

void main() {
  setUpAll(() async {
    await _font('Nunito', 'fonts/Nunito.ttf');
    final mi = '${Platform.environment['FLUTTER_ROOT'] ?? ''}/bin/cache/artifacts/material_fonts/materialicons-regular.otf';
    if (File(mi).existsSync()) await _font('MaterialIcons', mi);
  });
  tearDown(() {
    appLang.value = Lang.ru;
    C.dark = false;
  });

  for (final dark in [false, true]) {
    for (final l in Lang.values) {
      testWidgets('1.5 screens in ${l.name}, ${dark ? 'dark' : 'light'}', (t) async {
        SharedPreferences.setMockInitialValues({});
        await t.runAsync(save.load);
        appLang.value = l;
        C.dark = dark;
        save.name = 'Айдана';
        save.done.addAll(abacusTrack.units.first.lessons.map((x) => x.id));
        addTearDown(t.view.reset);
        final tag = '${l.name}-${dark ? 'dark' : 'light'}';
        await shot(t, TasksTab(onChange: () {}), 'tasks-$tag');
        await t.drag(find.byType(ListView).first, const Offset(0, -500));
        await t.pump();
        if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/tasks2-$tag.png'));
        await shot(t, const FlashTrainerScreen(), 'flash-$tag');
        await shot(t, const FreeAbacusScreen(), 'abacus-$tag');
        await shot(t, CertificateScreen(earnedCerts().first, fresh: true), 'cert-$tag');
        await shot(t, ProfileTab(onChange: () {}), 'profile-$tag');
        await t.drag(find.byType(ListView).first, const Offset(0, -900));
        await t.pump();
        if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/profile2-$tag.png'));
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
