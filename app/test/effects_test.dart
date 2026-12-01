import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/models.dart';
import 'package:stage_desk/effects.dart';
import 'package:stage_desk/music_sync.dart';

void main() {
  test('all effects stay inside the selected patch and brightness limit', () {
    for (final n in [1, 2, 16]) {
      final base = List.filled(n, const Lamp(0x123456, 27));
      final indices = [for (var i = 0; i < n; i += 2) i];
      for (final effect in LightEffect.values) {
        for (var step = 0; step < 24; step++) {
          final result = effect.frame(
            base,
            indices,
            step,
            0xff0000,
            0x0000ff,
            65,
          );
          for (var i = 0; i < n; i++) {
            expect(result[i].level, inInclusiveRange(0, 65));
            expect(result[i].rgb, inInclusiveRange(0, 0xffffff));
            if (!indices.contains(i)) expect(result[i], same(base[i]));
          }
        }
      }
    }
  });
  testWidgets('saved effect recalls swapped colours after reopening', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final desk = Desk(await SharedPreferences.getInstance());
    await desk.init();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1180, 820);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Future<void> tap(String text) async {
      await t.tap(find.text(text));
      await t.pumpAndSettle();
    }

    await t.pumpWidget(MaterialApp(home: EffectsScreen(desk)));
    await tap('Rhythm');
    await tap('Echo pulse');
    await t.tap(find.byTooltip('Swap colours A and B'));
    await t.pumpAndSettle();
    await tap('Favourites');
    await tap('Save current look…');
    await t.enterText(find.byType(TextFormField), 'Choir echo');
    await tap('Save');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: EffectsScreen(desk)));
    await tap('Favourites');
    await tap('Choir echo');
    expect(find.text('Echo pulse'), findsNWidgets(2));
    final previous = desk.last;
    await t.pump(const Duration(seconds: 2));
    expect(desk.last, previous);
    await t.tap(find.text('Start effect'));
    await t.pump();
    expect(desk.lamps.first.rgb, 0x0040ff);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'iPad keeps effect and music controls reachable in both orientations',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final d = Desk(await SharedPreferences.getInstance());
      await d.init();
      while (d.patch.length < 16) {
        d.resizePatch(add: true);
      }
      expect(
        EffectBank.values.expand((b) => b.patterns),
        unorderedEquals(LightEffect.values),
      );
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final size in [const Size(1180, 820), const Size(820, 1180)]) {
        t.view.physicalSize = size;
        await t.pumpWidget(MaterialApp(home: EffectsScreen(d)));
        await t.pumpAndSettle();
        for (final category in EffectBank.values) {
          await t.tap(find.text(category.label));
          await t.pumpAndSettle();
          for (final pattern in category.patterns) {
            expect(
              find.widgetWithText(OutlinedButton, pattern.label).hitTestable(),
              findsOneWidget,
            );
          }
        }
        for (final label in [
          'Brightness · 50%',
          'Speed · 90 steps/min',
          'Fixtures · 16 of 16',
          'Start effect',
          'Blackout',
        ]) {
          expect(find.text(label).hitTestable(), findsOneWidget);
        }
        await t.tap(find.text('Fixtures · 16 of 16'));
        await t.pumpAndSettle();
        await t.tap(find.text('First pair'));
        await t.tap(find.text('Use fixtures'));
        await t.pumpAndSettle();
        expect(find.text('Fixtures · 2 of 16'), findsOneWidget);
        await t.pumpWidget(
          MaterialApp(
            home: MusicSync(desk: d, song: d.song),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Run an effect'));
        await t.pumpAndSettle();
        if (size.width > size.height) {
          final mode = t.getRect(
            find.widgetWithText(ChoiceChip, 'Advance cues'),
          );
          final source = t.getRect(
            find.widgetWithText(ChoiceChip, 'Tap tempo'),
          );
          expect(mode.left, lessThan(18));
          expect(size.width - source.right, lessThan(18));
          expect(mode.center.dy, closeTo(source.center.dy, 1));
          expect(
            find.text('Effect brightness · 40%').hitTestable(),
            findsOneWidget,
          );
        }
        expect(find.text('Start listening').hitTestable(), findsOneWidget);
        expect(
          find.text('Microphone sensitivity · 50%').hitTestable(),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    },
  );
  testWidgets(
    'two-light swap plays consecutive steps and blackout stops playback',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final d = Desk(await SharedPreferences.getInstance());
      await d.init();
      d.groups['Pair'] = [0, 1];
      d.selectNamed('Pair');
      final other = d.lamps.last.rgb;
      await t.pumpWidget(MaterialApp(home: EffectsScreen(d)));
      final start = find.text('Start effect');

      await t.tap(start);
      await t.pump();
      expect(d.lamps.take(2).map((l) => l.rgb), [0xff0000, 0x0040ff]);
      await t.pump(const Duration(milliseconds: 700));
      await t.pump();
      expect(d.lamps.take(2).map((l) => l.rgb), [0x0040ff, 0xff0000]);
      expect(d.lamps.last.rgb, other);
      await t.tap(find.text('Blackout'));
      await t.pump();
      final last = d.last;
      await t.pump(const Duration(seconds: 2));
      expect(d.blackout, isTrue);
      expect(d.last, last);
      await t.pumpWidget(const SizedBox());
    },
  );
}
