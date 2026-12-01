import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/main.dart';
import 'package:stage_desk/models.dart';
import 'package:stage_desk/setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Desk d;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    d = Desk(await SharedPreferences.getInstance());
    await d.init();
  });
  testWidgets('live connection accepts the built-in LP007 patch', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: d,
            builder: (_, _) => SetupScreen(d),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Simulation mode'));
    await tester.pumpAndSettle();
    expect(d.sim, isFalse);
    expect(d.patch.every((f) => !f.confirmed), isTrue);
    expect(d.patch.every((f) => f.readyForOutput), isTrue);
    expect(d.patch.map((f) => f.start), [1, 4, 7, 10]);
  });
  test(
    'fixture count survives reopening and cues use the expanded patch',
    () async {
      final original = d.scenes.first.lamps.first;
      for (var i = 0; i < 20; i++) {
        d.resizePatch(add: true);
      }
      expect(d.patch.length, maxFixtures);
      expect(d.patch.last.start, 46);
      expect(d.indices.length, maxFixtures);
      expect(d.scenes.first.lamps.first, original);
      expect(d.scenes.first.lamps.last.level, 0);
      await d.advanceOrRestart();
      expect(d.simulator.target.length, maxFixtures);
      d.select(Group.single, maxFixtures - 1);
      await d.adjust(color: 0x00ff00, level: 30);
      expect(d.simulator.target.last.rgb, 0x00ff00);
      await d.save();
      final reopened = Desk(d.prefs);
      await reopened.init();
      expect(reopened.patch.length, maxFixtures);
      for (var i = 0; i < maxFixtures; i++) {
        reopened.resizePatch(add: false);
      }
      expect(reopened.patch.length, 1);
      expect(reopened.scenes.every((s) => s.lamps.length == 1), isTrue);
      expect(Group.outer.indices(0, 1), [0]);
      expect(reopened.freeRgbAddress, 4);
    },
  );
  test('outer selection and saved scene survive reopening', () async {
    final original = List.of(d.lamps);
    expect(Group.inner.indices(0), [1, 2]);
    expect(Group.single.indices(3), [3]);
    d.select(Group.outer);
    await d.adjust(color: 0xfabbaa, level: 35);
    d.scenes.add(Scene('custom', 'Outer wash', List.of(d.lamps)));
    await d.save();
    final reopened = Desk(d.prefs);
    await reopened.init();
    expect(reopened.scene('custom').lamps.map((l) => l.level), [
      35,
      original[1].level,
      original[2].level,
      35,
    ]);
    expect(reopened.lamps.map((l) => l.rgb), [
      0xfabbaa,
      original[1].rgb,
      original[2].rgb,
      0xfabbaa,
    ]);
  });
  test(
    'rapid colour and group changes use the fixtures selected at each tap',
    () async {
      d.select(Group.outer);
      final first = d.adjust(color: 0xffba68);
      d.select(Group.inner);
      final second = d.adjust(color: 0x4e86ff);
      d.select(Group.single, 2);
      final third = d.adjust(level: 31);
      await Future.wait([first, second, third]);
      expect(d.lamps.map((l) => l.rgb), [
        0xffba68,
        0x4e86ff,
        0x4e86ff,
        0xffba68,
      ]);
      expect(d.lamps.map((l) => l.level), [85, 82, 31, 85]);
    },
  );
  test('patch checks complete ranges, fixed and master channels', () {
    expect(patchError(d.patch), isNull);
    d.patch.last.start = 510;
    expect(patchError(d.patch), isNull);
    d.patch.last.count = 4;
    expect(patchError(d.patch), isNotNull);
    d.patch.last.start = 3;
    expect(patchError(d.patch), isNotNull);
    d.patch.last.start = 40;
    d.patch.last.master = 4;
    d.patch.last.fixed = {4: 12};
    expect(patchError(d.patch), isNotNull);
    d.patch.last.count = 5;
    d.patch.last.fixed = {5: 12};
    expect(patchError(d.patch), isNull);
  });
  test('cue identity follows reordering and repeated scenes', () {
    final intro = d.song.cues.first;
    d.song.cues.add(Cue('encore', 'Encore', intro.scene));
    d.reorder(d.song, 3, 0);
    expect(d.index, 1);
    expect(d.next!.name, 'Verse');
    expect(d.song.cues.last.scene, intro.scene);
  });
  test('double tap or reconnect cannot skip a cue', () async {
    await Future.wait([d.advanceOrRestart(), d.advanceOrRestart()]);
    await d.sync();
    await d.advanceOrRestart();
    expect(d.activeCue, 'verse');
    expect(d.next!.name, 'Chorus');
    await d.simulator.put('blackout', {
      'enabled': true,
      'id': 'other',
      'previous': d.last,
      'boot': d.boot,
    });
    await d.adjust(level: 12);
    expect(d.blackout, isTrue);
    expect(d.last, 'other');
  });
  test('retries are idempotent and blackout interrupts a fade', () async {
    final look = [for (var i = 0; i < 4; i++) Lamp(0xdd8822, 25 + i * 15)];
    final request = {
      'boot': d.boot,
      'previous': d.last,
      'id': 'a',
      'cue': 'verse',
      'scene': 'blue',
      'fixtures': look.map((l) => l.toJson()).toList(),
      'fadeMs': 4000,
    };
    await d.simulator.put('output', request);
    final start = d.simulator.start;
    await d.simulator.put('output', request);
    expect(d.simulator.start, start);
    final off = {'boot': d.boot, 'previous': 'a', 'id': 'b', 'enabled': true};
    await d.simulator.put('blackout', off);
    await d.simulator.put('blackout', off);
    expect(d.simulator.current.every((l) => l.level == 0), isTrue);
    await d.simulator.put('blackout', {
      'boot': d.boot,
      'previous': 'b',
      'id': 'c',
      'enabled': false,
    });
    expect(d.simulator.current.map((l) => l.level), look.map((l) => l.level));
    await expectLater(d.simulator.put('output', request), throwsStateError);
  });
  testWidgets('dark console adapts across iPad rotation and narrow windows', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    t.view.physicalSize = const Size(820, 1180);
    await t.pumpWidget(StageDesk(d));
    await t.pumpAndSettle();
    final title = find.text('Live console');
    expect(Theme.of(t.element(title)).brightness, Brightness.dark);
    final fixtures = find.text('Fixture controls'),
        song = find.text('Amazing Grace');
    expect(t.getCenter(fixtures).dx, greaterThan(t.getCenter(song).dx));
    expect(find.text('Cue list'), findsOneWidget);
    await t.tap(find.text('Outer pair'));
    await t.pumpAndSettle();
    final before = List.of(d.lamps);
    t.view.physicalSize = const Size(1180, 820);
    await t.pumpAndSettle();
    expect(
      t.getCenter(fixtures).dx,
      greaterThan(t.getCenter(find.text('Stage monitor')).dx),
    );
    await t.tap(find.text('Custom colour'));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    final field = t.getRect(find.byKey(const ValueKey('colour-spectrum')));
    await t.tapAt(Offset(field.left + field.width / 2, field.bottom - 1));
    await t.pumpAndSettle();
    expect(d.simulator.target.first.rgb, isNot(before.first.rgb));
    expect(d.simulator.target[1].rgb, before[1].rgb);
    await t.tap(find.byTooltip('Cancel'));
    await t.pumpAndSettle();
    expect(
      d.simulator.target.map((lamp) => lamp.rgb),
      before.map((lamp) => lamp.rgb),
    );
    await t.tap(find.text('Custom colour'));
    await t.pumpAndSettle();
    await t.tapAt(Offset(field.left + field.width / 2, field.bottom - 1));
    await t.pumpAndSettle();
    final shade = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(Slider),
    );
    await t.tap(shade);
    await t.pumpAndSettle();
    await t.tap(find.text('Apply colour'));
    await t.pumpAndSettle();
    expect(d.lamps.first.rgb, equals(d.lamps.last.rgb));
    expect((d.lamps.first.rgb >> 16), lessThan(4));
    expect((d.lamps.first.rgb & 255), inInclusiveRange(120, 135));
    expect(d.lamps[1].rgb, before[1].rgb);
    expect(d.lamps[2].rgb, before[2].rgb);
    expect(d.lamps.map((l) => l.level), before.map((l) => l.level));
    t.view.physicalSize = const Size(390, 820);
    await t.pumpAndSettle();
    expect(find.text('Cue list'), findsNothing);
    expect(d.group, Group.outer);
    expect(find.text('Next cue').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('compact live screen advances then restores and switches tabs', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 667);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(StageDesk(d));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Intro'), findsOneWidget);
    await t.tap(find.text('Next cue'));
    await t.pumpAndSettle();
    expect(d.activeCue, 'verse');
    await t.tap(find.text('Blackout'));
    await t.pumpAndSettle();
    expect(d.blackout, isTrue);
    expect(find.text('Simulator accepted · Blackout'), findsOneWidget);
    await t.ensureVisible(find.text('Blacked out', skipOffstage: false));
    await t.pumpAndSettle();
    expect(find.text('Blacked out'), findsOneWidget);
    await t.tap(find.text('Restore lights'));
    await t.pumpAndSettle();
    expect(d.blackout, isFalse);
    await t.tap(find.text('Songs & scenes'));
    await t.pumpAndSettle();
    expect(find.text('Amazing Grace'), findsOneWidget);
    await t.tap(find.text('Setup'));
    await t.pumpAndSettle();
    expect(find.text('Fixture patch'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    expect(t.takeException(), isNull);
  });
}
