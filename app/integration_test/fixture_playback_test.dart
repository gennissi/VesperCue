import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/main.dart';

/// Samples the visible centre of each light cone, including the inward angle.
Future<List<List<int>>> pixels(WidgetTester t, String key) async {
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(ValueKey(key)),
  );
  final image = await boundary.toImage(pixelRatio: 1);
  try {
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    return [
      for (final x in [.1475, .3875, .6125, .8525])
        [
          for (int c = 0; c < 3; c++)
            data.getUint8(
              4 *
                      ((image.height * .55).floor() * image.width +
                          (image.width * x).floor()) +
                  c,
            ),
        ],
    ];
  } finally {
    image.dispose();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'fixture colours reach the visible beams and previews play entirely offline',
    (t) async {
      SharedPreferences.setPrefix('fixture_preview_test.');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('desk.v1');
      final d = Desk(prefs);
      await d.init();
      d.fade = 300;
      await t.pumpWidget(StageDesk(d));
      await t.pumpAndSettle();
      final beams = find.byKey(const ValueKey('live-beams'));
      Future<void> visible(Finder f) async {
        if (f.evaluate().isEmpty) {
          final list = find.byKey(const PageStorageKey('live'));
          await t.scrollUntilVisible(
            f,
            identical(f, beams) ? -230 : 230,
            scrollable: find.descendant(
              of: list,
              matching: find.byType(Scrollable),
            ),
          );
        }
        if (f.hitTestable().evaluate().isNotEmpty) return;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
      }

      Future<void> tap(Finder f) async {
        await visible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await visible(beams);
      var before = await pixels(t, 'live-beams');
      final expected = d.lamps.map((l) => l.rgb).toList();
      final levels = d.lamps.map((l) => l.level).toList();
      for (final (group, preset, rgb, affected) in [
        ('Outer pair', 'Warm amber', 0xffba68, [0, 3]),
        ('Inner pair', 'Lavender', 0xbe7bff, [1, 2]),
        ('Individual', 'Blue', 0x4e86ff, [2]),
        ('All', 'Warm amber', 0xffba68, [0, 1, 2, 3]),
        ('Outer pair', 'Blue', 0x4e86ff, [0, 3]),
      ]) {
        if (group == 'Individual') {
          await visible(beams);
          final rect = t.getRect(beams);
          await t.tapAt(
            rect.topLeft + Offset(rect.width * .625, rect.height * .55),
          );
          await t.pumpAndSettle();
          expect(d.indices, [2]);
        } else {
          await tap(find.widgetWithText(ChoiceChip, group));
        }
        final choice = find.widgetWithText(ChoiceChip, preset);
        await tap(choice);
        expect(t.widget<ChoiceChip>(choice).selected, isTrue);
        final old = List.of(expected);
        for (final i in affected) {
          expected[i] = rgb;
        }
        expect(d.lamps.map((l) => l.rgb), expected);
        expect(d.lamps.map((l) => l.level), levels);
        await visible(beams);
        final after = await pixels(t, 'live-beams');
        for (int i = 0; i < 4; i++) {
          if (old[i] == expected[i]) {
            expect(after[i], before[i], reason: 'Unaffected beam ${i + 1}');
          } else {
            expect(
              after[i],
              isNot(before[i]),
              reason: 'Visible beam ${i + 1} should change for $group',
            );
          }
        }
        before = after;
      }

      // Repeat the reported sequence and sample the actual stage after the fade.
      await tap(find.widgetWithText(ChoiceChip, 'All'));
      final blue = find.widgetWithText(ChoiceChip, 'Blue');
      await tap(blue);
      expect(find.text('Selected · Blue'), findsOneWidget);
      await visible(beams);
      final blueBeams = await pixels(t, 'live-beams');
      final custom = find.widgetWithText(TextButton, 'Custom colour');
      await tap(custom);
      final field = t.getRect(find.byKey(const ValueKey('colour-spectrum')));
      await t.tapAt(
        field.topLeft + Offset(field.width * .836, field.height * .64),
      );
      await t.pumpAndSettle();
      await tap(find.text('Apply colour'));
      final rgb = d.lamps.first.rgb;
      final hex = '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
      final readout = find.byKey(const ValueKey('selected-colour'));
      expect(find.text('Selected · $hex'), findsOneWidget);
      expect(t.widget<Material>(readout).color, Color(0xff000000 | rgb));
      expect(t.widget<ChoiceChip>(blue).selected, isFalse);
      expect(d.lamps.every((lamp) => lamp.rgb == rgb), isTrue);
      expect(d.lamps.map((lamp) => lamp.level), levels);
      await visible(beams);
      final customBeams = await pixels(t, 'live-beams');
      for (final (i, pixel) in customBeams.indexed) {
        expect(pixel[0], greaterThan(blueBeams[i][0]));
        expect(pixel[0], greaterThan(pixel[1]));
        expect(pixel[2], greaterThan(pixel[1]));
        expected[i] = rgb;
      }
      await tap(readout);
      await tap(find.widgetWithText(InkWell, 'Green').last);
      await tap(find.byTooltip('Cancel'));
      expect(find.text('Selected · $hex'), findsOneWidget);
      expect(d.lamps.map((lamp) => lamp.rgb), expected);

      final last = d.last, liveScene = d.activeScene;
      final open = find.widgetWithText(TextButton, 'Play song preview');
      await visible(open);
      await t.tap(open);
      await t.pump(const Duration(milliseconds: 650));
      expect(find.text('Offline preview'), findsOneWidget);
      await t.tap(find.text('Pause'));
      await t.pumpAndSettle();
      final frozen = await pixels(t, 'preview-beams');
      await t.pump(const Duration(milliseconds: 600));
      expect(await pixels(t, 'preview-beams'), frozen);
      await t.tap(find.byTooltip('Next preview cue'));
      await t.pumpAndSettle();
      expect(find.text('Verse'), findsOneWidget);
      await t.tap(find.byTooltip('Previous cue'));
      await t.pumpAndSettle();
      expect(find.text('Intro'), findsOneWidget);
      await t.tap(find.text('Resume'));
      await t.pump();
      for (final name in ['Verse', 'Chorus', 'Closing', 'Replay']) {
        final deadline = DateTime.now().add(const Duration(seconds: 6));
        while (find.text(name).evaluate().isEmpty &&
            DateTime.now().isBefore(deadline)) {
          await t.pump(const Duration(milliseconds: 150));
        }
        expect(find.text(name), findsOneWidget);
      }
      expect(d.last, last);
      expect(d.activeScene, liveScene);
      expect(d.lamps.map((l) => l.rgb), expected);
      await t.tap(find.text('Replay'));
      await t.pump();
      expect(find.text('Intro'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();

      await tap(find.text('Songs & scenes'));
      await tap(find.text('Scenes (4)'));
      final play = find.byTooltip('Play scene: Golden hour');
      await visible(play);
      await t.tap(play);
      await t.pumpAndSettle();
      expect(find.text('Preview complete'), findsOneWidget);
      expect(find.text('95%'), findsNWidgets(2));
      expect(find.text('90%'), findsNWidgets(2));
      expect(d.last, last);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      await prefs.remove('desk.v1');
    },
  );
}
