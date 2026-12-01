import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/controller.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/models.dart';

void main() {
  test('HTTP blackout overtakes an unacknowledged cue and survives a fresh status read', () async {
    SharedPreferences.setMockInitialValues({});
    final desk = Desk(await SharedPreferences.getInstance());
    final controller = Simulator();
    final cueReceived = Completer<void>(), releaseCue = Completer<void>();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      if (!releaseCue.isCompleted) releaseCue.complete();
      await server.close(force: true);
    });
    var reachable = true;
    var writes = 0;
    server.listen((request) async {
      if (!reachable) {
        request.response.statusCode = 503;
        await request.response.close();
        return;
      }
      final route = request.uri.pathSegments.last;
      Json status;
      if (request.method == 'GET') {
        status = await controller.status();
      } else {
        writes++;
        final command =
            jsonDecode(await utf8.decoder.bind(request).join()) as Json;
        status = await controller.put(route, command);
        if (route == 'output') {
          expect(
            (command['patch'] as List).every((f) => f['confirmed'] == true),
            isTrue,
          );
          cueReceived.complete();
          await releaseCue.future;
        }
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(status));
      await request.response.close();
    });
    await desk.init();
    expect(desk.patch.every((f) => !f.confirmed), isTrue);
    await desk.mode(false, host: '127.0.0.1:${server.port}');
    final cue = desk.advanceOrRestart();
    await cueReceived.future.timeout(const Duration(seconds: 3));
    await desk.dark(true);
    expect(desk.commandStatus, 'Controller accepted · Blackout');
    expect(controller.blackout, isTrue);
    releaseCue.complete();
    await cue;
    await desk.sync();
    expect(desk.activeCue, 'verse');
    expect(desk.blackout, isTrue);
    // Restoring the controller's existing look does not transmit a patch.
    desk.patch.first.red = 2;
    desk.patch.first.green = 1;
    await desk.dark(false);
    expect(desk.commandStatus, 'Controller accepted · Restore');
    expect(desk.blackout, isFalse);
    final restored = desk.last;
    final priorWrites = writes;
    reachable = false;
    await desk.sync();
    expect(desk.online, isFalse);
    await desk.advanceOrRestart();
    reachable = true;
    await desk.sync();
    expect(desk.online, isTrue);
    expect(desk.activeCue, 'verse');
    expect(desk.last, restored);
    expect(writes, priorWrites);
    await desk.output(desk.lamps, desk.activeCue, desk.activeScene);
    expect(desk.last, restored);
    expect(desk.error, isNotNull);
  });
}
