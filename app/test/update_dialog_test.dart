import 'package:arithmetix/i18n.dart';
import 'package:arithmetix/update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final l in Lang.values) {
    testWidgets('the update dialog lays out (${l.name})', (t) async {
      appLang.value = l;
      addTearDown(() => appLang.value = Lang.ru);
      t.view.physicalSize = const Size(1080, 2200);
      t.view.devicePixelRatio = 2.7;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => showUpdateDialog(c, '1.3.0'), child: const Text('open')))))));
      await t.tap(find.text('open'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(tr('Вышла новая версия {v}!', {'v': '1.3.0'})), findsOneWidget);
      await t.tap(find.text(tr('ПОЗЖЕ')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlertDialog), findsNothing);
    });
  }
}
