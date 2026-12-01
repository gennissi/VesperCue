import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/fixture_check.dart';
import 'package:stage_desk/models.dart';
import 'package:stage_desk/service.dart';
import 'package:stage_desk/show_file.dart';

void main() {
  late Desk d;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    d = Desk(await SharedPreferences.getInstance());
    await d.init();
  });
  testWidgets(
    'last cue waits for the operator to start the next service song',
    (t) async {
      final second = Song('other', 'Second song', [
        Cue('opening', 'Opening', 'amber'),
      ]);
      d.songs.add(second);
      d.setlist = [d.song.id, second.id];
      await d.output(d.scene('lilac').lamps, 'closing', 'lilac');
      await t.pumpWidget(MaterialApp(home: Performance(d)));
      await t.pumpAndSettle();
      expect(d.selected, 'demo');
      await t.tap(find.text('Start next song · Second song'));
      await t.pumpAndSettle();
      expect(d.selected, second.id);
      expect(d.activeCue, 'opening');
      expect(find.text('End of service'), findsOneWidget);
      expect(ShowFile.parse(d.exportShow()).data['setlist'], d.setlist);
    },
  );
  testWidgets(
    'fixture check identifies one light and blacks out after marking it',
    (t) async {
      await t.pumpWidget(MaterialApp(home: FixtureCheck(d)));
      await t.tap(find.text('Identify at 10% white'));
      await t.pumpAndSettle();
      expect(d.lamps.map((l) => l.level), [10, 0, 0, 0]);
      await t.tap(find.text('Seen'));
      await t.pumpAndSettle();
      expect(d.blackout, isTrue);
      await t.tap(find.text('Identify at 10% white'));
      await t.pumpAndSettle();
      expect(d.lamps.map((l) => l.level), [0, 10, 0, 0]);
    },
  );
}
