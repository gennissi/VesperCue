import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'show_file.dart';
import 'controller.dart';

class Desk extends ChangeNotifier {
  final SharedPreferences prefs;
  final Simulator simulator = Simulator();
  late Controller controller = simulator;
  List<Scene> scenes = demoScenes();
  List<Song> songs = [demoSong()];
  List<Fixture> patch = [
    for (final (i, n) in [
      'Left Outer',
      'Left Inner',
      'Right Inner',
      'Right Outer',
    ].indexed)
      Fixture(n, 1 + 3 * i),
  ];
  List<String> setlist = ['demo'];
  String selected = 'demo',
      address = '192.168.4.1',
      activeCue = 'intro',
      activeScene = 'dusk',
      last = '',
      boot = '';
  String? error;
  bool sim = true, online = false, blackout = false;
  String? _pendingId;
  String _pendingAction = '', _lastAction = '';
  bool get busy => _pendingId != null;
  bool get canBlackout =>
      online && _pendingAction != 'blackout' && (!blackout || busy);
  int fade = 1200, focus = 0;
  Group group = Group.all;
  Map<String, List<int>> groups = {};
  String? namedGroup;
  int grandMaster = 100;
  bool supportsMaster = false;
  List<Lamp> lamps = demoScenes().first.lamps;
  late List<Lamp> previewFrom = lamps;
  int previewDuration = 0, revision = 0;
  final previewClock = Stopwatch();
  List<int> get indices =>
      groups[namedGroup] ?? group.indices(focus, patch.length);
  Song get song => songs.firstWhere((s) => s.id == selected);
  int get index => song.cues.indexWhere((c) => c.id == activeCue);
  Cue? get next => index + 1 < song.cues.length ? song.cues[index + 1] : null;
  Scene scene(String id) => scenes.firstWhere((s) => s.id == id);
  bool get canSend => online && !busy;
  String? get commandStatus {
    if (busy) {
      return switch (_pendingAction) {
        'blackout' => 'Sending blackout…',
        'restore' => 'Sending restore…',
        _ => 'Sending lighting change…',
      };
    }
    if (last.isEmpty) return null;
    final sender = sim ? 'Simulator' : 'Controller';
    final cueName = songs
        .expand((s) => s.cues)
        .where((c) => c.id == activeCue)
        .firstOrNull
        ?.name;
    final sceneName = scenes
        .where((s) => s.id == activeScene)
        .firstOrNull
        ?.name;
    final detail = switch (_lastAction) {
      'blackout' => 'Blackout',
      'restore' => 'Restore',
      'output' when activeScene.isEmpty => 'Fixture output',
      'output' when cueName != null => 'Cue “$cueName”',
      'output' when sceneName != null => 'Scene “$sceneName”',
      'output' => 'Fixture output',
      _ => 'Lighting command',
    };
    return '$sender accepted · $detail';
  }

  int? _editFade;
  Completer<void>? _editBatch;
  List<Lamp>? _editTarget;
  List<Lamp> get controlLamps => _editTarget ?? lamps;
  bool get canAdjust =>
      online &&
      !blackout &&
      (!busy || (_editBatch != null && _pendingAction == 'output'));

  DateTime _lastNext = DateTime.fromMillisecondsSinceEpoch(0);
  Desk(this.prefs);
  Future<void> init() async {
    final raw = prefs.getString('desk.v1');
    if (raw != null) {
      final j = jsonDecode(raw);
      songs = [for (final x in j['songs']) Song.read(x)];
      scenes = [for (final x in j['scenes']) Scene.read(x)];
      patch = [for (final x in j['patch']) Fixture.read(x)];
      groups = readGroups(j['groups'] ?? {}, patch.length);
      simulator.grandMaster = j['simMaster'] ?? 100;
      setlist = List<String>.from(j['setlist'] ?? songs.map((s) => s.id));
      selected = j['selected'];
      address = j['address'];
      fade = j['fade'];
      sim = j['sim'];
      simulator.target = Lamp.list(j['simLamps']);
      simulator.from = simulator.target;
      simulator.blackout = j['simBlackout'];
      simulator.scene = j['simScene'];
      simulator.cue = j['simCue'];
    }
    lamps = fitLamps(lamps, patch.length);
    previewFrom = fitLamps(previewFrom, patch.length);
    controller = sim ? simulator : NetworkController(address);
    await sync();
  }

  Future<void> save() async {
    final ok = await prefs.setString(
      'desk.v1',
      jsonEncode({
        'songs': songs.map((e) => e.toJson()).toList(),
        'scenes': scenes.map((e) => e.toJson()).toList(),
        'patch': patch.map((e) => e.toJson()).toList(),
        'selected': selected,
        'setlist': setlist,
        'groups': groups,
        'simMaster': simulator.grandMaster,
        'address': address,
        'fade': fade,
        'sim': sim,
        'simLamps': simulator.target.map((e) => e.toJson()).toList(),
        'simBlackout': simulator.blackout,
        'simScene': simulator.scene,
        'simCue': simulator.cue,
      }),
    );
    if (!ok) throw StateError('Local save failed');
  }

  int controllerLimit = 4;
  int? get freeRgbAddress {
    final used = {
      for (final f in patch)
        for (int n = f.start; n < f.start + f.count; n++) n,
    };
    for (int start = 1; start <= 510; start++) {
      if (!used.contains(start) &&
          !used.contains(start + 1) &&
          !used.contains(start + 2)) {
        return start;
      }
    }
    return null;
  }

  void resizePatch({required bool add}) {
    if (!sim || busy) return;
    if (add) {
      final start = freeRgbAddress;
      if (start == null || patch.length >= maxFixtures) return;
      patch.add(Fixture('PAR ${patch.length + 1}', start));
    } else {
      if (patch.length <= 1) return;
      patch.removeLast();
    }
    final n = patch.length;
    for (final scene in scenes) {
      scene.lamps = fitLamps(scene.lamps, n);
    }
    groups = {
      for (final e in groups.entries)
        if (e.value.any((i) => i < n))
          e.key: e.value.where((i) => i < n).toList(),
    };
    if (!groups.containsKey(namedGroup)) namedGroup = null;
    focus = focus.clamp(0, n - 1);
    simulator.target = fitLamps(simulator.target, n);
    simulator.from = fitLamps(simulator.from, n);
    lamps = fitLamps(lamps, n);
    previewFrom = fitLamps(previewFrom, n);
    revision++;
    changed();
  }

  void changed() {
    notifyListeners();
    unawaited(save());
  }

  void accept(Json j, {String? action}) {
    final targets = Lamp.list(j['target']), current = Lamp.list(j['current']);
    controllerLimit = j['maxFixtures'] ?? 4;
    if (targets.isEmpty ||
        targets.length > maxFixtures ||
        current.length != targets.length) {
      throw const FormatException('Invalid fixture count');
    }
    if (!online || j['boot'] != boot || j['last'] != last) {
      previewFrom = fitLamps(current, patch.length);
      previewDuration = j['remainingMs'];
      previewClock
        ..reset()
        ..start();
      revision++;
    }
    lamps = fitLamps(targets, patch.length);
    supportsMaster = j['grandMaster'] is int;
    grandMaster = j['grandMaster'] ?? 100;
    blackout = j['blackout'];
    hasLook = j['hasLook'] ?? true;
    activeCue = j['cue'];
    activeScene = j['scene'];
    _lastAction =
        j['lastAction'] ??
        action ??
        (j['last'] == last && j['boot'] == boot ? _lastAction : '');
    last = j['last'];
    boot = j['boot'];
    online = true;
    error = null;
  }

  bool _refreshing = false;
  int _generation = 0;
  Future<void> sync() async {
    if (busy || _refreshing) return;
    final token = _generation;
    _refreshing = true;
    try {
      final j = await controller.status();
      if (token == _generation && !busy) accept(j);
    } catch (_) {
      if (token == _generation) {
        online = false;
        error = 'Controller offline. Join its Wi-Fi, then reconnect.';
      }
    } finally {
      if (token == _generation) {
        _refreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> mode(bool simulation, {String? host}) async {
    if (busy) return;
    _generation++;
    _refreshing = false;
    if (host != null) address = host;
    sim = simulation;
    last = boot = _lastAction = '';
    online = false;
    controller = sim ? simulator : NetworkController(address);
    notifyListeners();
    await save();
    await sync();
  }

  void selectNamed(String name) {
    if (!groups.containsKey(name)) return;
    namedGroup = name;
    notifyListeners();
  }

  void select(Group value, [int? i]) {
    namedGroup = null;
    group = value;
    if (i != null) focus = i;
    notifyListeners();
  }

  Future<void> command(String path, Json data, {bool persist = true}) async {
    final darken = path == 'blackout' && data['enabled'] == true;
    if (darken ? !canBlackout : !canSend) return;
    if (!sim && path == 'output' && controllerLimit == 4 && patch.length != 4) {
      error = 'Install controller firmware 1.3 to send a variable-size patch.';
      notifyListeners();
      return;
    }
    if (!sim &&
        path == 'output' &&
        (patchError(patch) != null || patch.any((f) => !f.readyForOutput))) {
      error =
          patchError(patch) ??
          'Open Setup to confirm your fixture patch before sending a new cue.';
      notifyListeners();
      return;
    }
    if (darken) {
      // Unsent edits must never replay after blackout or restore.
      _editBatch = null;
      _editTarget = null;
    }
    final expected = last, session = boot, interrupted = _pendingId;
    final id = newId(), token = ++_generation;
    final action = path == 'output'
        ? 'output'
        : darken
        ? 'blackout'
        : 'restore';
    _pendingId = id;
    _pendingAction = action;
    _refreshing = false;
    notifyListeners();
    try {
      if (!darken) {
        final fresh = await controller.status();
        if (token != _generation) return;
        accept(fresh);
        if (expected != last || session != boot) {
          error = 'Controller changed. Check the stage before continuing.';
          return;
        }
      }
      final body = {
        'id': id,
        'previous': expected,
        'boot': session,
        if (darken && interrupted != null) 'supersedes': interrupted,
        ...data,
      };
      Json reply;
      try {
        reply = await controller.put(path, body);
      } on ControllerConflict {
        if (token != _generation) return;
        final fresh = await controller.status();
        if (token != _generation) return;
        accept(fresh);
        // Firmware 1.0 only understands a single predecessor. Retry once if the
        // interrupted command is exactly the command that won the race.
        if (!darken || interrupted != last || boot != session) {
          error = 'Controller changed. Check the stage before continuing.';
          return;
        }
        reply = await controller.put(path, {...body, 'previous': last});
      }
      if (token != _generation) return;
      if (reply['last'] != id || reply['boot'] != session) {
        throw StateError('Missing acknowledgement');
      }
      accept(reply, action: action);
      try {
        if (persist) await save();
      } catch (_) {
        if (token == _generation) {
          error = 'Controller accepted the command. Local settings could not be saved.';
        }
      }
    } catch (_) {
      if (token == _generation) {
        online = false;
        error = 'Command unconfirmed. Reconnect to read controller status.';
      }
    } finally {
      if (token == _generation) {
        _pendingId = null;
        _pendingAction = '';
        notifyListeners();
      }
    }
  }

  Future<void> output(
    List<Lamp> values,
    String cue,
    String scene, {
    int? time,
    int? master,
    bool persist = true,
  }) => command('output', {
    'cue': cue,
    'scene': scene,
    'fadeMs': time ?? fade,
    if (supportsMaster) 'grandMaster': master ?? grandMaster,
    'fixtures': values.map((e) => e.toJson()).toList(),
    'patch': [
      for (final f in patch) {...f.toJson(), 'confirmed': f.readyForOutput},
    ],
  }, persist: persist);
  Future<void> setMaster(int value) async {
    if (!supportsMaster || !canSend || blackout || !hasLook) return;
    await output(
      lamps,
      activeCue,
      activeScene,
      time: 0,
      master: value.clamp(0, 100),
    );
  }

  Future<void> previousCue() async {
    if (!canSend || blackout || index < 1) return;
    final c = song.cues[index - 1];
    await output(scene(c.scene).lamps, c.id, c.scene);
  }

  String exportShow() => jsonEncode({
    'format': 'VesperCue',
    'version': 1,
    'patch': patch.map((f) => f.toJson()).toList(),
    'scenes': scenes.map((s) => s.toJson()).toList(),
    'songs': songs.map((s) => s.toJson()).toList(),
    'groups': groups,
    'selected': selected,
    'setlist': setlist,
    'fade': fade,
  });

  Future<void> importShow(ShowFile show) async {
    if (!sim || busy) {
      throw StateError('Switch to Simulation to import a show.');
    }
    final settings = jsonDecode(prefs.getString('desk.v1') ?? '{}') as Json;
    settings.addAll(show.data);
    final dark = List.filled(show.patch.length, const Lamp(0xffffff, 0));
    settings.addAll({
      'sim': true,
      'address': address,
      'simBlackout': true,
      'simScene': '',
      'simCue': '',
      'simMaster': 100,
      'simLamps': dark.map((l) => l.toJson()).toList(),
    });
    if (!await prefs.setString('desk.v1', jsonEncode(settings))) {
      throw StateError('Could not save the imported show.');
    }
    focus = 0;
    group = Group.all;
    namedGroup = null;
    simulator.duration = 0;
    await init();
    notifyListeners();
  }

  bool hasLook = true;
  Future<void> advanceOrRestart() async {
    final now = DateTime.now();
    if (!canSend ||
        (blackout && hasLook) ||
        now.difference(_lastNext).inMilliseconds < 650 ||
        song.cues.isEmpty) {
      return;
    }
    final c = next ?? song.cues.first;
    _lastNext = now;
    await output(scene(c.scene).lamps, c.id, c.scene);
  }

  Future<void> adjust({int? color, int? level, int? fadeMs}) {
    if (!canAdjust) return Future.value();
    _editFade = fadeMs;
    final selected = indices;
    _editTarget = [
      for (final (i, lamp) in controlLamps.indexed)
        selected.contains(i)
            ? Lamp(color ?? lamp.rgb, level ?? lamp.level)
            : lamp,
    ];
    final running = _editBatch;
    if (running != null) {
      notifyListeners();
      return running.future;
    }
    final batch = _editBatch = Completer<void>();
    unawaited(_sendEdits(batch));
    return batch.future;
  }

  Future<void> _sendEdits(Completer<void> batch) async {
    try {
      while (identical(_editBatch, batch)) {
        final target = _editTarget!;
        await output(target, activeCue, '', time: _editFade);
        if (identical(target, _editTarget) ||
            error != null ||
            !canSend ||
            blackout) {
          break;
        }
      }
    } finally {
      if (identical(_editBatch, batch)) {
        _editTarget = null;
        _editBatch = null;
        notifyListeners();
      }
      batch.complete();
    }
  }

  Future<void> dark(bool enabled) => command('blackout', {'enabled': enabled});
  Song? get nextServiceSong {
    final pos = setlist.indexOf(selected);
    if (pos < 0 || pos + 1 >= setlist.length) return null;
    return songs.firstWhere((s) => s.id == setlist[pos + 1]);
  }

  Future<void> startServiceSong(Song s) async {
    if (!canSend || (blackout && hasLook) || s.cues.isEmpty) return;
    final first = s.cues.first;
    await output(scene(first.scene).lamps, first.id, first.scene);
    if (error == null && activeCue == first.id && activeScene == first.scene) {
      chooseSong(s);
    }
  }

  void chooseSong(Song s) {
    selected = s.id;
    changed();
  }

  void reorder(Song s, int from, int to) {
    final c = s.cues.removeAt(from);
    s.cues.insert(to, c);
    changed();
  }
}
