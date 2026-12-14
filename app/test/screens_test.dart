// The new screens of 1.3.0 lay out on a phone in all three languages (no overflow errors).
import 'package:arithmetix/blitz.dart';
import 'package:arithmetix/i18n.dart';
import 'package:arithmetix/lesson_screen.dart';
import 'package:arithmetix/main.dart';
import 'package:arithmetix/placement.dart';
import 'package:arithmetix/save.dart';
import 'package:arithmetix/tasks_tab.dart';
import 'package:arithmetix/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> show(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  await t.pumpWidget(MaterialApp(home: Scaffold(body: SafeArea(child: w))));
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  tearDown(() => appLang.value = Lang.ru);

  for (final l in Lang.values) {
    testWidgets('tasks, «Молния», sign-in and placement screens in ${l.name}', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.runAsync(save.load);
      appLang.value = l;
      save.gems = 500;
      save.mistakes = [];
      addTearDown(t.view.reset);
      await show(t, TasksTab(onChange: () {}));
      await t.drag(find.byType(ListView).first, const Offset(0, -3000));
      await t.pump();
      await show(t, const BlitzScreen());
      await t.tap(find.byType(BigButton));
      await t.pump(const Duration(milliseconds: 300));
      await show(t, const AuthScreen(login: true));
      await show(t, LessonScreen(lesson: placementLesson(), mode: LessonMode.placement));
      await show(t, const PlacementResult(opened: 12));
      await show(t, const NewPasswordScreen());
      await t.pumpWidget(const SizedBox()); // stops the «Молния» timer
    });
  }
}
