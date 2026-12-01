import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/controller.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/models.dart';

class DelayedController implements Controller {
  final Future<Json> Function() read;
  final Future<Json> Function(String, Json) write;
  DelayedController(this.read, this.write);

  @override
  Future<Json> status() => read();
  @override
  Future<Json> put(String path, Json body) => write(path, body);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Desk desk;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    desk = Desk(await SharedPreferences.getInstance());
    await desk.init();
  });

  test(
    'blackout bypasses a pending status check and cancels its unsent cue',
    () async {
      final status = Completer<Json>();
      final before = await desk.simulator.status();
      final writes = <String>[];
      desk.controller = DelayedController(() => status.future, (path, body) {
        writes.add(path);
        return desk.simulator.put(path, body);
      });
      final cue = desk.advanceOrRestart();
      expect(desk.busy, isTrue);
      expect(desk.canBlackout, isTrue);
      await desk.dark(true);
      status.complete(before);
      await cue;
      expect(writes, ['blackout']);
      expect(desk.activeCue, 'intro');
      expect(desk.commandStatus, 'Simulator accepted · Blackout');
    },
  );

  test(
    'blackout cancels queued fixture edits even when their first reply is late',
    () async {
      final firstApplied = Completer<void>(), release = Completer<void>();
      final sent = <String>[];
      desk.controller = DelayedController(desk.simulator.status, (
        path,
        body,
      ) async {
        sent.add(path);
        final reply = await desk.simulator.put(path, body);
        if (path == 'output') {
          firstApplied.complete();
          await release.future;
        }
        return reply;
      });
      desk.select(Group.outer);
      final first = desk.adjust(color: 0xffba68);
      await firstApplied.future;
      desk.select(Group.inner);
      final queued = desk.adjust(color: 0xff0000);
      await desk.dark(true);
      await desk.dark(false);
      release.complete();
      await Future.wait([first, queued]);
      expect(sent, ['output', 'blackout', 'blackout']);
      expect(desk.lamps.map((l) => l.rgb), [
        0xffba68,
        0x687dff,
        0x687dff,
        0xffba68,
      ]);
      expect(desk.commandStatus, 'Simulator accepted · Restore');
    },
  );

  for (final cueArrivesFirst in [true, false]) {
    test(
      'delayed cue cannot undo blackout (cue arrives first: $cueArrivesFirst)',
      () async {
        final cueInFlight = Completer<void>(), releaseCue = Completer<void>();
        final blackoutApplied = Completer<void>(),
            releaseBlackout = Completer<void>();
        late Json blackoutRequest;
        desk.controller = DelayedController(desk.simulator.status, (
          path,
          body,
        ) async {
          if (path == 'output') {
            cueInFlight.complete();
            if (cueArrivesFirst) {
              final reply = await desk.simulator.put(path, body);
              await releaseCue.future;
              return reply;
            }
            await releaseCue.future;
            return desk.simulator.put(path, body);
          }
          blackoutRequest = body;
          final reply = await desk.simulator.put(path, body);
          blackoutApplied.complete();
          await releaseBlackout.future;
          return reply;
        });
        final cue = desk.advanceOrRestart();
        await cueInFlight.future;
        final off = desk.dark(true);
        await blackoutApplied.future;
        expect(desk.commandStatus, 'Sending blackout…');
        expect(desk.canBlackout, isFalse);
        await desk.dark(true);
        releaseCue.complete();
        await cue;
        expect(desk.busy, isTrue);
        expect(desk.blackout, isFalse); // The blackout reply has not arrived.
        releaseBlackout.complete();
        await off;
        expect(desk.blackout, isTrue);
        expect(desk.online, isTrue);
        expect(desk.activeCue, cueArrivesFirst ? 'verse' : 'intro');
        expect(desk.last, blackoutRequest['id']);
        expect(desk.commandStatus, 'Simulator accepted · Blackout');
        final previousLevels = desk.lamps.map((l) => l.level).toList();
        desk.controller = desk.simulator;
        await desk.dark(false);
        expect(desk.lamps.map((l) => l.level), previousLevels);
        expect(desk.commandStatus, 'Simulator accepted · Restore');
        await expectLater(
          desk.simulator.put('blackout', blackoutRequest),
          throwsStateError,
        );
        expect(desk.simulator.blackout, isFalse);
      },
    );
  }

  test('a lost reply is only confirmed after status reconciliation', () async {
    desk.controller = DelayedController(desk.simulator.status, (
      path,
      body,
    ) async {
      await desk.simulator.put(path, body);
      throw TimeoutException('reply lost');
    });
    await desk.advanceOrRestart();
    expect(desk.online, isFalse);
    expect(desk.commandStatus, isNull);
    expect(desk.error, contains('unconfirmed'));
    await desk.sync();
    expect(desk.commandStatus, 'Simulator accepted · Cue “Verse”');
    expect(desk.next!.name, 'Chorus');
  });

  test(
    'legacy controller retries blackout against only the known interrupted ID',
    () async {
      final inFlight = Completer<void>(), release = Completer<void>();
      int attempts = 0;
      desk.controller = DelayedController(desk.simulator.status, (
        path,
        body,
      ) async {
        final oldBody = Map.of(body)..remove('supersedes');
        if (path == 'blackout') attempts++;
        final reply = await desk.simulator.put(path, oldBody);
        if (path == 'output') {
          inFlight.complete();
          await release.future;
        }
        return reply..remove('lastAction');
      });
      final cue = desk.advanceOrRestart();
      await inFlight.future;
      await desk.dark(true);
      expect(attempts, 2);
      release.complete();
      await cue;
      expect(desk.blackout, isTrue);
      expect(desk.commandStatus, 'Simulator accepted · Blackout');
    },
  );
}
