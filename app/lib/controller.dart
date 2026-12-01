import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class ControllerConflict extends StateError {
  ControllerConflict() : super('Controller state changed');
}

abstract interface class Controller {
  Future<Json> status();
  Future<Json> put(String path, Json body);
}

class Simulator implements Controller {
  final String boot = newId();
  String last = '', lastAction = '', cue = 'intro', scene = 'dusk';
  bool blackout = false;
  List<Lamp> target = demoScenes().first.lamps;
  late List<Lamp> from = target;
  final clock = Stopwatch()..start();
  int start = 0, duration = 0, grandMaster = 100;
  List<Lamp> get current {
    if (blackout) return [for (final x in target) Lamp(x.rgb, 0)];
    final t = duration == 0
        ? 1.0
        : ((clock.elapsedMilliseconds - start) / duration).clamp(0.0, 1.0);
    return [
      for (int i = 0; i < target.length; i++) Lamp.mix(from[i], target[i], t),
    ];
  }

  @override
  Future<Json> status() async => {
    'controller': 'VesperCue simulator',
    'hasLook': true,
    'firmware': '1.4',
    'grandMaster': grandMaster,
    'maxFixtures': maxFixtures,
    'lastAction': lastAction,
    'boot': boot,
    'last': last,
    'cue': cue,
    'scene': scene,
    'blackout': blackout,
    'current': current.map((e) => e.toJson()).toList(),
    'target': target.map((e) => e.toJson()).toList(),
    'remainingMs': blackout
        ? 0
        : (duration - (clock.elapsedMilliseconds - start)).clamp(0, duration),
  };
  @override
  Future<Json> put(String path, Json body) async {
    if (body['boot'] != boot) throw ControllerConflict();
    if (body['id'] == last) return status();
    final supersedes =
        path == 'blackout' &&
        body['enabled'] == true &&
        last.isNotEmpty &&
        body['supersedes'] == last;
    if (body['previous'] != last && !supersedes) throw ControllerConflict();
    if (path == 'blackout') {
      blackout = body['enabled'];
      duration = 0;
    } else {
      from = fitLamps(current, (body['fixtures'] as List).length);
      target = Lamp.list(body['fixtures']);
      grandMaster = body['grandMaster'] ?? 100;
      duration = body['fadeMs'];
      start = clock.elapsedMilliseconds;
      cue = body['cue'];
      scene = body['scene'];
      blackout = false;
    }
    lastAction = path == 'output'
        ? 'output'
        : blackout
        ? 'blackout'
        : 'restore';
    last = body['id'];
    return status();
  }
}

class NetworkController implements Controller {
  final String address;
  NetworkController(this.address);
  Future<Json> _request(String path, [Json? body]) async {
    final uri = Uri.http(address, '/api/$path');
    final resp =
        await (body == null
                ? http.get(uri)
                : http.put(
                    uri,
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 3));
    if (resp.statusCode == 409) throw ControllerConflict();
    if (resp.statusCode != 200) {
      throw StateError('Controller returned ${resp.statusCode}');
    }
    return jsonDecode(resp.body) as Json;
  }

  @override
  Future<Json> status() => _request('status');
  @override
  Future<Json> put(String path, Json body) => _request(path, body);
}
