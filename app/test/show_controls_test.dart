import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/show_file.dart';

void main() {
  late Desk desk;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    desk = Desk(await SharedPreferences.getInstance());
    await desk.init();
  });
  test(
    'portable show restores groups, songs, scenes and patch in simulation',
    () async {
      desk.resizePatch(add: true);
      desk.groups['Choir'] = [0, 4];
      desk.selectNamed('Choir');
      await desk.adjust(color: 0x445566);
      expect(desk.lamps[4].rgb, 0x445566);
      expect(desk.lamps[1].rgb, isNot(0x445566));
      final before = desk.exportShow();
      desk.resizePatch(add: false);
      expect(desk.groups['Choir'], [0]);
      await desk.importShow(ShowFile.parse(before));
      expect(desk.exportShow(), before);
      expect(desk.blackout, isTrue);
      final reopened = Desk(desk.prefs);
      await reopened.init();
      expect(reopened.exportShow(), before);
      final damaged = jsonDecode(before);
      damaged['songs'][0]['cues'][0]['scene'] = 'missing';
      expect(() => ShowFile.parse(jsonEncode(damaged)), throwsFormatException);
      damaged['songs'] = jsonDecode(before)['songs'];
      damaged['groups']['Choir'] = [99];
      expect(() => ShowFile.parse(jsonEncode(damaged)), throwsFormatException);
    },
  );
  test(
    'master is independent of scene levels and previous cue survives blackout',
    () async {
      final levels = desk.lamps.map((l) => l.level).toList();
      await desk.setMaster(0);
      expect(desk.grandMaster, 0);
      expect(desk.lamps.map((l) => l.level), levels);
      await desk.advanceOrRestart();
      expect(desk.activeCue, 'verse');
      expect(desk.grandMaster, 0);
      await desk.setMaster(63);
      await desk.dark(true);
      await desk.previousCue();
      expect(desk.activeCue, 'verse');
      await desk.dark(false);
      await desk.previousCue();
      expect(desk.activeCue, 'intro');
      expect(desk.grandMaster, 63);
      expect(desk.lamps.map((l) => l.level), levels);
    },
  );
}
