import 'dart:convert';

import 'models.dart';

Map<String, List<int>> readGroups(dynamic raw, int count) {
  final groups = <String, List<int>>{};
  for (final entry in (raw as Map).entries) {
    final name = entry.key as String;
    final members = List<int>.from(entry.value);
    if (name.trim().isEmpty ||
        members.isEmpty ||
        members.toSet().length != members.length ||
        members.any((i) => i < 0 || i >= count)) {
      throw const FormatException('Invalid fixture group.');
    }
    groups[name] = members;
  }
  return groups;
}

class ShowFile {
  final Json data;
  final List<Fixture> patch;
  ShowFile._(this.data, this.patch);
  factory ShowFile.parse(String text) {
    final j = jsonDecode(text) as Json;
    if (j['format'] != 'VesperCue' || j['version'] != 1) {
      throw const FormatException('Unsupported show file.');
    }
    final patch = [for (final f in j['patch']) Fixture.read(f)];
    final issue = patchError(patch);
    if (issue != null) throw FormatException(issue);
    final scenes = [for (final s in j['scenes']) Scene.read(s)];
    final songs = [for (final s in j['songs']) Song.read(s)];
    final ids = scenes.map((s) => s.id).toSet();
    if (ids.length != scenes.length ||
        ids.contains('') ||
        scenes.any(
          (s) =>
              s.lamps.length != patch.length ||
              s.lamps.any(
                (l) =>
                    l.level < 0 ||
                    l.level > 100 ||
                    l.rgb < 0 ||
                    l.rgb > 0xffffff,
              ),
        )) {
      throw const FormatException('Invalid scene or fixture count.');
    }
    if (songs.map((s) => s.id).toSet().length != songs.length ||
        !songs.any((s) => s.id == j['selected']) ||
        songs.any(
          (s) =>
              s.cues.map((c) => c.id).toSet().length != s.cues.length ||
              s.cues.any((c) => !ids.contains(c.scene)),
        )) {
      throw const FormatException('Invalid song or cue reference.');
    }
    if (j['fade'] is! int || j['fade'] < 0 || j['fade'] > 5000) {
      throw const FormatException('Invalid fade duration.');
    }
    readGroups(j['groups'], patch.length);
    final order = List<String>.from(j['setlist'] ?? songs.map((s) => s.id));
    if (order.toSet().length != order.length ||
        order.any((id) => !songs.any((s) => s.id == id))) {
      throw const FormatException('Invalid service setlist.');
    }
    return ShowFile._({
      'setlist': order,
      for (final key in [
        'patch',
        'songs',
        'scenes',
        'groups',
        'fade',
        'selected',
      ])
        key: j[key],
    }, patch);
  }
}
