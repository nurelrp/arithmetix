// Plays a whole mental-trick lesson by reading each question and typing the answer,
// then checks the result screen and the saved progress.
import 'package:arithmetix/course.dart';
import 'package:arithmetix/lesson_screen.dart';
import 'package:arithmetix/save.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

int solve(String q) {
  final m = RegExp(r'^(\d+) ([+−×]) (\d+)').firstMatch(q)!;
  final a = int.parse(m[1]!), b = int.parse(m[3]!);
  return switch (m[2]) { '+' => a + b, '−' => a - b, _ => a * b };
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  testWidgets('a lesson can be finished and is saved', (t) async {
    SharedPreferences.setMockInitialValues({});
    await save.load();
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.7;
    final lesson = mentalTrack.lessons.firstWhere((l) => l.id == 'm1');
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => LessonScreen(lesson: lesson))), child: const Text('go')))))));
    await t.tap(find.text('go'));
    await settle(t);
    await t.tap(find.text('ПОНЯТНО'));
    await settle(t);
    var steps = 0;
    while (find.text('Урок пройден!').evaluate().isEmpty && steps++ < 30) {
      final q = find.textContaining(' = ?').evaluate().single.widget as Text;
      final ans = solve(q.data!);
      final opt = find.text('$ans');
      if (find.text('Выбери ответ'.toUpperCase()).evaluate().isNotEmpty) {
        await t.tap(opt.first);
      } else {
        for (final ch in '$ans'.split('')) {
          await t.tap(find.text(ch).last);
          await t.pump();
        }
      }
      await t.pump();
      await t.tap(find.text('ПРОВЕРИТЬ'));
      await settle(t);
      expect(find.textContaining('Правильный ответ'), findsNothing, reason: q.data);
      await t.tap(find.text('ПРОДОЛЖИТЬ'));
      await settle(t);
    }
    expect(find.text('Урок пройден!'), findsOneWidget);
    expect(save.done, contains('m1'));
    expect(save.xp, 15);
    expect(save.streak, 1);
    expect(save.hearts, maxHearts);
  });
}
