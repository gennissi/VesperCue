import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/main.dart';
import 'package:stage_desk/scene_colours.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'rehearse the demo, save an outer-pair look, reopen and recall it',
    (t) async {
      SharedPreferences.setPrefix('rehearsal_test.');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('desk.v1');
      final desk = Desk(prefs);
      await desk.init();
      await t.pumpWidget(StageDesk(desk));
      await t.pumpAndSettle();
      for (final id in ['verse', 'chorus', 'closing']) {
        await t.tap(find.text('Next cue'));
        await t.pumpAndSettle();
        expect(desk.activeCue, id);
      }
      await t.tap(find.text('Blackout'));
      await t.pumpAndSettle();
      expect(desk.blackout, isTrue);
      await t.tap(find.text('Restore lights'));
      await t.pumpAndSettle();
      expect(desk.blackout, isFalse);
      await t.tap(find.text('Outer pair'));
      await t.pumpAndSettle();
      final custom = find.widgetWithText(TextButton, 'Custom colour');
      await t.ensureVisible(custom);
      await t.pumpAndSettle();
      await t.tap(custom);
      await t.pumpAndSettle();
      await t.tap(find.text('Cyan'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Cancel'));
      await t.pumpAndSettle();
      expect(desk.lamps.every((l) => l.rgb == 0xdaabff), isTrue);
      await t.tap(custom);
      await t.pumpAndSettle();
      final spectrum = find.byKey(const ValueKey('colour-spectrum'));
      await t.drag(spectrum, const Offset(35, 24));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(InkWell, 'Blue').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Apply colour'));
      await t.pumpAndSettle();
      expect(desk.lamps.map((l) => l.rgb), [
        0x4e86ff,
        0xdaabff,
        0xdaabff,
        0x4e86ff,
      ]);
      final save = find.text('Save as scene');
      await t.scrollUntilVisible(
        save,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(save);
      await t.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      final leftInner = find.descendant(
        of: dialog,
        matching: find.text('Left Inner'),
      );
      final savedOutput = desk.last;
      await t.tap(leftInner);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(InkWell, 'Cyan').last);
      await t.pumpAndSettle();
      final colourPreviews = find.byType(SceneColours);
      final edited = [0x4e86ff, 0x27d7de, 0xdaabff, 0x4e86ff];
      expect(
        t.widget<SceneColours>(colourPreviews.last).lamps.map((l) => l.rgb),
        edited,
      );
      await t.tap(find.text('Apply colour'));
      await t.pumpAndSettle();
      expect(find.text('Cyan · 55%'), findsOneWidget);
      expect(desk.lamps[1].rgb, 0xdaabff);
      expect(desk.last, savedOutput);
      await t.enterText(find.byType(TextFormField), 'Outer blue');
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(desk.scenes.last.name, 'Outer blue');
      await t.pumpWidget(const SizedBox());
      await prefs.reload();
      final reopened = Desk(prefs);
      await reopened.init();
      expect(reopened.scenes.last.name, 'Outer blue');
      expect(reopened.scenes.last.lamps.map((l) => l.rgb), edited);
      await t.pumpWidget(StageDesk(reopened));
      await t.pumpAndSettle();
      await t.tap(find.text('Restart song'));
      await t.pumpAndSettle();
      await t.tap(find.text('Songs & scenes'));
      await t.pumpAndSettle();
      await t.tap(find.text('Scenes (5)'));
      await t.pumpAndSettle();
      final savedName = find.text('Outer blue');
      await t.scrollUntilVisible(
        savedName,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      final recall = find.widgetWithText(OutlinedButton, 'Recall').last;
      await t.ensureVisible(recall);
      await t.tap(recall);
      await t.pumpAndSettle();
      expect(reopened.lamps.map((l) => l.rgb), edited);
      await t.tap(find.text('Songs (1)'));
      await t.pumpAndSettle();
      final addCue = find.text('Add cue');
      await t.ensureVisible(addCue);
      await t.tap(addCue);
      await t.pumpAndSettle();
      await t.tap(find.byType(DropdownButtonFormField<String>));
      await t.pumpAndSettle();
      final savedChoice = find.text('Outer blue').last;
      await t.ensureVisible(savedChoice);
      await t.tap(savedChoice);
      await t.pumpAndSettle();
      final selectedLook = find
          .descendant(of: dialog, matching: find.byType(SceneColours))
          .hitTestable();
      expect(
        t.widget<SceneColours>(selectedLook).lamps.map((l) => l.rgb),
        edited,
      );
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      await prefs.remove('desk.v1');
    },
  );
}
