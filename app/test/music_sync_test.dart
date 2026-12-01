import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/beat_detector.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/music_sync.dart';

Uint8List pcm(int milliseconds, {bool tone = false}) {
  final samples = BeatDetector.sampleRate * milliseconds ~/ 1000;
  final data = ByteData(samples * 2);
  for (int i = 0; tone && i < samples; i++) {
    data.setInt16(
      i * 2,
      (16000 * math.sin(2 * math.pi * 100 * i / BeatDetector.sampleRate))
          .round(),
      Endian.little,
    );
  }
  return data.buffer.asUint8List();
}

class _TestMicrophone extends Fake implements AudioRecorder {
  final bool allowed;
  _TestMicrophone({this.allowed = true});
  final input = StreamController<Uint8List>();
  bool released = false;
  @override
  Future<bool> hasPermission({bool request = true}) async => allowed;
  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    expect(config.encoder, AudioEncoder.pcm16bits);
    expect(config.numChannels, 1);
    return input.stream;
  }

  @override
  Stream<RecordState> onStateChanged() => const Stream.empty();
  @override
  Future<void> dispose() async {
    released = true;
    unawaited(input.close());
  }
}

void main() {
  test(
    'counts attacks across odd packet boundaries and ignores steady sound',
    () {
      final data = BytesBuilder()..add(pcm(400));
      for (int i = 0; i < 4; i++) {
        data
          ..add(pcm(70, tone: true))
          ..add(pcm(430));
      }
      data
        ..add(pcm(1500, tone: true))
        ..add(pcm(1000));
      final bytes = data.takeBytes();
      final detector = BeatDetector();
      int beats = 0;
      for (int i = 0; i < bytes.length; i += 451) {
        beats += detector.add(
          Uint8List.sublistView(bytes, i, math.min(bytes.length, i + 451)),
        );
      }
      expect(beats, 5);
      expect(detector.level, 0);
    },
  );

  test('tempo estimates use audio timestamps and expire after silence', () {
    final detector = BeatDetector();
    detector.add(pcm(400));
    for (int i = 0; i < 5; i++) {
      detector.add(pcm(70, tone: true));
      detector.add(pcm(430));
    }
    expect(detector.bpm, 120);
    detector.add(pcm(3000));
    expect(detector.bpm, isNull);
  });

  testWidgets('tap tempo steps effects without opening the microphone', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(900, 1600);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final desk = Desk(await SharedPreferences.getInstance());
    await desk.init();
    await t.pumpWidget(
      MaterialApp(
        home: MusicSync(
          desk: desk,
          song: desk.song,
          openMic: () => throw StateError('Unexpected microphone access'),
        ),
      ),
    );
    Future<void> tap(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pump();
    }

    await tap('Run an effect');
    await tap('Tap tempo');
    await tap('Tap the beat');
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tap('Tap the beat');
    await tap('Start tempo');
    await t.pump(const Duration(milliseconds: 1200));
    await t.pump();
    expect(desk.lamps.first.rgb, 0xff0000);
    expect(desk.lamps[1].rgb, 0x0040ff);
    await tap('Stop tempo');
    final last = desk.last;
    await t.pump(const Duration(seconds: 2));
    expect(desk.last, last);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'soundcheck monitors only, then effects follow beats and respect Hold',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(900, 1600);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final desk = Desk(await SharedPreferences.getInstance());
      await desk.init();
      final mic = _TestMicrophone();
      await t.pumpWidget(
        MaterialApp(
          home: MusicSync(desk: desk, song: desk.song, openMic: () => mic),
        ),
      );
      Future<void> tap(String label) async {
        final f = find.text(label);
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pump();
      }

      Future<void> twoBeats() async {
        for (int i = 0; i < 2; i++) {
          mic.input.add(pcm(430));
          mic.input.add(pcm(70, tone: true));
          await t.pump();
        }
      }

      await tap('Listen only');
      await tap('Start listening');
      final before = desk.last;
      await twoBeats();
      expect(desk.last, before);
      expect(find.text('120 BPM'), findsOneWidget);
      final cue = desk.activeCue, untouched = desk.lamps[2];
      await tap('Run an effect');
      await twoBeats();
      expect(desk.lamps.take(2).map((l) => l.rgb), [0xff0000, 0x0040ff]);
      expect(desk.lamps.first.level, 40);
      await tap('Hold');
      final held = desk.last;
      await twoBeats();
      expect(desk.last, held);
      await tap('Resume');
      await twoBeats();
      expect(desk.lamps.take(2).map((l) => l.rgb), [0x0040ff, 0xff0000]);
      expect(desk.activeCue, cue);
      expect(desk.lamps[2].rgb, untouched.rgb);
      await tap('Stop listening');
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'microphone cues in simulation, stops at blackout and handles denial',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(430, 940);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final desk = Desk(await SharedPreferences.getInstance());
      await desk.init();
      final mic = _TestMicrophone(), denied = _TestMicrophone(allowed: false);
      final inputs = [mic, denied];
      await t.pumpWidget(
        MaterialApp(
          home: MusicSync(
            desk: desk,
            song: desk.song,
            openMic: () => inputs.removeAt(0),
          ),
        ),
      );
      await t.ensureVisible(find.text('2'));
      await t.tap(find.text('2'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Start listening'));
      await t.tap(find.text('Start listening'));
      await t.pumpAndSettle();
      expect(find.text('Listening for beats'), findsOneWidget);
      final original = desk.activeCue;
      mic.input.add(pcm(450));
      mic.input.add(pcm(70, tone: true));
      await t.pump();
      expect(desk.activeCue, original);
      mic.input.add(pcm(430));
      mic.input.add(pcm(70, tone: true));
      await t.pumpAndSettle();
      expect(desk.activeCue, 'verse');
      expect(desk.lamps.first.rgb, desk.scene('blue').lamps.first.rgb);
      await t.tap(find.text('Blackout'));
      await t.pumpAndSettle();
      expect(desk.blackout, isTrue);
      expect(mic.released, isTrue);
      await t.ensureVisible(find.text('Restore lights'));
      await t.tap(find.text('Restore lights'));
      await t.pumpAndSettle();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await t.pumpAndSettle();
      expect(desk.blackout, isFalse);
      expect(
        t
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Start listening'),
            )
            .onPressed,
        isNotNull,
      );
      await t.tap(find.text('Start listening'));
      await t.pumpAndSettle();
      expect(find.textContaining('Allow microphone access'), findsOneWidget);
      expect(denied.released, isTrue);
      final reopened = Desk(desk.prefs);
      await reopened.init();
      expect(reopened.song.beatsPerCue, 2);
    },
  );
}
