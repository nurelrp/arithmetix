import 'package:arithmetix/i18n.dart';
import 'package:arithmetix/main.dart';
import 'package:arithmetix/save.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ListView, Scrollable, Size;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => appLang.value = Lang.ru);

  testWidgets('tapping a language on the first screen switches the text at once', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(save.load);
    save.onboarded = false;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    appLang.value = Lang.ru;
    await t.pumpWidget(const ArithmetixApp());
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('НАЧАТЬ'), findsOneWidget);
    await t.tap(find.text('English'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('START'), findsOneWidget);
    expect(save.lang, 'en');
    await t.tap(find.text('Кыргызча'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('БАШТОО'), findsOneWidget);
  });

  testWidgets('switching in the profile keeps the profile open', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(save.load);
    save.onboarded = true;
    appLang.value = Lang.ru;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    await t.pumpWidget(const ArithmetixApp());
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Профиль'));
    await t.pump(const Duration(milliseconds: 300));
    await t.scrollUntilVisible(find.text('English'), 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
    await t.pump();
    await t.tap(find.text('English'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text("Today's goal"), findsOneWidget); // the profile is still open (it scrolls back to the top)
    expect(find.text('Profile'), findsOneWidget);
  });
}
