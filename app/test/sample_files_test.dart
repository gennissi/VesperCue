import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/show_file.dart';

void main() {
  for (final (name, count) in [
    ('two-light-rehearsal', 2),
    ('four-light-service', 4),
  ]) {
    test('import and play $name in Simulation', () async {
      SharedPreferences.setMockInitialValues({});
      final desk = Desk(await SharedPreferences.getInstance());
      await desk.init();
      final file = File('../samples/$name.json');
      await desk.importShow(ShowFile.parse(await file.readAsString()));
      expect(desk.patch.length, count);
      expect(desk.sim, isTrue);
      await desk.dark(false);
      await desk.advanceOrRestart();
      expect(desk.error, isNull);
      expect(desk.activeCue, 'intro');
      expect(desk.lamps.first.rgb, 0xff0000);
      expect(desk.lamps[1].rgb, 0x0040ff);
    });
  }
}
