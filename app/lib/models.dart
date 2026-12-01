import 'dart:math';

import 'package:flutter/material.dart';

typedef Json = Map<String, dynamic>;
String newId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';

class Lamp {
  final int rgb;
  final int level;
  const Lamp(this.rgb, this.level);
  Color get color => Color(0xff000000 | rgb);
  Json toJson() => {'rgb': rgb, 'level': level};
  factory Lamp.read(Json j) => Lamp(j['rgb'], j['level']);
  static List<Lamp> list(dynamic j) => [for (final x in j) Lamp.read(x)];
  static Lamp mix(Lamp a, Lamp b, double t) => Lamp(
    Color.lerp(a.color, b.color, t)!.toARGB32() & 0xffffff,
    (a.level + (b.level - a.level) * t).round(),
  );
}

class Fixture {
  String name;
  int start, count, red, green, blue, master;
  Map<int, int> fixed;
  bool confirmed;
  Fixture(
    this.name,
    this.start, {
    this.count = 3,
    this.red = 1,
    this.green = 2,
    this.blue = 3,
    this.master = 0,
    this.fixed = const {},
    this.confirmed = false,
  });
  bool get isLp007Rgb =>
      count == 3 &&
      red == 1 &&
      green == 2 &&
      blue == 3 &&
      master == 0 &&
      fixed.isEmpty;
  bool get readyForOutput => confirmed || isLp007Rgb;
  Json toJson() => {
    'name': name,
    'start': start,
    'count': count,
    'red': red,
    'green': green,
    'blue': blue,
    'master': master,
    'fixed': {for (final e in fixed.entries) '${e.key}': e.value},
    'confirmed': confirmed,
  };
  factory Fixture.read(Json j) => Fixture(
    j['name'],
    j['start'],
    count: j['count'],
    red: j['red'],
    green: j['green'],
    blue: j['blue'],
    master: j['master'],
    fixed: {
      for (final e in (j['fixed'] as Map).entries) int.parse(e.key): e.value,
    },
    confirmed: j['confirmed'],
  );
}

const maxFixtures = 16;
List<Lamp> fitLamps(List<Lamp> lamps, int count) => [
  for (int i = 0; i < count; i++)
    i < lamps.length ? lamps[i] : const Lamp(0xffffff, 0),
];

String? patchError(List<Fixture> patch) {
  final used = <int>{};
  if (patch.isEmpty || patch.length > maxFixtures) {
    return 'Use 1 to $maxFixtures fixtures.';
  }
  for (final f in patch) {
    if (f.name.trim().isEmpty) return 'Enter a fixture name.';
    if (f.count < 3 || f.start < 1 || f.start + f.count - 1 > 512) {
      return 'Fixture ranges must fit inside DMX channels 1–512.';
    }
    final offsets = [
      f.red,
      f.green,
      f.blue,
      if (f.master != 0) f.master,
      ...f.fixed.keys,
    ];
    if (offsets.any((n) => n < 1 || n > f.count) ||
        offsets.toSet().length != offsets.length) {
      return 'Assign each function its own channel within this profile.';
    }
    if (f.fixed.values.any((n) => n < 0 || n > 255)) {
      return 'Fixed values must be between 0 and 255.';
    }
    for (int i = f.start; i < f.start + f.count; i++) {
      if (!used.add(i)) {
        return 'The address range for ${f.name} overlaps another fixture.';
      }
    }
  }
  return null;
}

enum Group {
  all('All'),
  inner('Inner pair'),
  outer('Outer pair'),
  single('Individual');

  final String title;
  const Group(this.title);
  List<int> indices(int focus, [int count = 4]) => switch (this) {
    Group.all => List.generate(count, (i) => i),
    Group.inner => {(count - 1) ~/ 2, count ~/ 2}.toList(),
    Group.outer => {0, count - 1}.toList(),
    Group.single => [focus],
  };
}

class Scene {
  String id, name;
  List<Lamp> lamps;
  Scene(this.id, this.name, this.lamps);
  Json toJson() => {
    'id': id,
    'name': name,
    'lamps': lamps.map((x) => x.toJson()).toList(),
  };
  factory Scene.read(Json j) =>
      Scene(j['id'], j['name'], Lamp.list(j['lamps']));
}

class Cue {
  String id, name, scene;
  Cue(this.id, this.name, this.scene);
  Json toJson() => {'id': id, 'name': name, 'scene': scene};
  factory Cue.read(Json j) => Cue(j['id'], j['name'], j['scene']);
}

class Song {
  String id, name;
  List<Cue> cues;
  int beatsPerCue;
  Song(this.id, this.name, this.cues, {this.beatsPerCue = 4});
  Json toJson() => {
    'id': id,
    'name': name,
    'cues': cues.map((x) => x.toJson()).toList(),
    'beatsPerCue': beatsPerCue,
  };
  factory Song.read(Json j) => Song(
    j['id'],
    j['name'],
    [for (final x in j['cues']) Cue.read(x)],
    beatsPerCue: [1, 2, 4, 8].contains(j['beatsPerCue']) ? j['beatsPerCue'] : 4,
  );
}

List<Scene> demoScenes() => [
  Scene('dusk', 'Violet hour', [
    const Lamp(0xbe7bff, 85),
    const Lamp(0x687dff, 82),
    const Lamp(0x687dff, 82),
    const Lamp(0xbe7bff, 85),
  ]),
  Scene('blue', 'Blue velvet', List.filled(4, const Lamp(0x4e86ff, 75))),
  Scene('amber', 'Golden hour', [
    const Lamp(0xff9350, 95),
    const Lamp(0xffcd79, 90),
    const Lamp(0xffcd79, 90),
    const Lamp(0xff9350, 95),
  ]),
  Scene('lilac', 'Soft lavender', List.filled(4, const Lamp(0xdaabff, 55))),
];
Song demoSong() => Song('demo', 'Amazing Grace', [
  Cue('intro', 'Intro', 'dusk'),
  Cue('verse', 'Verse', 'blue'),
  Cue('chorus', 'Chorus', 'amber'),
  Cue('closing', 'Closing', 'lilac'),
]);
