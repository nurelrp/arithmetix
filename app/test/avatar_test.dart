import 'package:arithmetix/i18n.dart';
import 'package:arithmetix/main.dart';
import 'package:arithmetix/save.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size, TextField;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the first screens let you pick an avatar, and it is saved', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(save.load);
    save.onboarded = false;
    appLang.value = Lang.ru;
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    await t.pumpWidget(const ArithmetixApp());
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('НАЧАТЬ'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(find.byType(TextField), 'Айбек');
    await t.pump();
    await t.tap(find.text('ДАЛЬШЕ').last);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 20; i++) { await t.pump(const Duration(milliseconds: 100)); }
    await t.tap(find.text('Лиса'));
    await t.pump();
    expect(save.avatar, 1);
    await t.tap(find.text('ДАЛЬШЕ').last);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('ДАЛЬШЕ').last);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('Я новичок'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 100));
    final stored = await t.runAsync(() async => (await SharedPreferences.getInstance()).getString('arx.v1'));
    expect(stored, contains('"avatar":1'));
  });
}
