import 'package:flutter/material.dart';

import 'desk.dart';
import 'models.dart';
import 'service.dart';
import 'live.dart';
import 'scene_player.dart';
import 'style.dart';

import 'scene_colours.dart';

class LibraryScreen extends StatefulWidget {
  final Desk d;
  const LibraryScreen(this.d, {super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool scenes = false;
  String? expanded;
  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
      children: [
        Text('Songs & scenes', style: heading(36)),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: Text('Songs (${d.songs.length})'),
              icon: const Icon(Icons.queue_music),
            ),
            ButtonSegment(
              value: true,
              label: Text('Scenes (${d.scenes.length})'),
              icon: const Icon(Icons.palette_outlined),
            ),
          ],
          selected: {scenes},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => scenes = v.first),
        ),
        if (!scenes)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.queue_music),
              label: const Text('Service setlist'),
              onPressed: () => openSetlist(context, d),
            ),
          ),
        SectionTitle(
          scenes ? 'Saved looks' : 'Song library',
          action: TextButton.icon(
            icon: const Icon(Icons.add, size: 18),
            label: Text(scenes ? 'Save look' : 'New song'),
            onPressed: () async {
              if (scenes) {
                await saveScene(context, d);
                return;
              }
              final name = await nameDialog(
                context,
                'New song',
                label: 'Song name',
              );
              if (name == null) return;
              final s = Song(newId(), name, []);
              d.songs.add(s);
              expanded = s.id;
              d.changed();
            },
          ),
        ),
        if (scenes)
          for (final s in d.scenes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Box(
                child: Column(
                  children: [
                    SceneColours(s.lamps, d.patch),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(child: Text(s.name, style: heading(19))),
                        Tooltip(
                          message: 'Play scene: ${s.name}',
                          child: TextButton.icon(
                            onPressed: () => previewScene(context, d, s),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 18,
                            ),
                            label: const Text('Play'),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: d.canSend && !d.blackout
                              ? () async {
                                  await d.output(s.lamps, '', s.id);
                                  if (context.mounted &&
                                      d.online &&
                                      d.activeScene == s.id) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Recalled ${s.name}.'),
                                      ),
                                    );
                                  }
                                }
                              : null,
                          child: const Text('Recall'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        if (!scenes)
          for (final s in d.songs) ...[
            Box(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    onTap: () => setState(
                      () => expanded = (expanded ?? d.selected) == s.id
                          ? ''
                          : s.id,
                    ),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: selectedPanel,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.library_music_outlined),
                    ),
                    title: Text(s.name, style: heading(22)),
                    subtitle: Text(
                      '${s.cues.length} cues${s.id == d.selected ? ' · Selected for Live' : ''}',
                      style: small,
                    ),
                    trailing: Icon(
                      (expanded ?? d.selected) == s.id
                          ? Icons.expand_less
                          : Icons.expand_more,
                    ),
                  ),
                  if ((expanded ?? d.selected) == s.id) ...[
                    const Divider(height: 1),
                    for (final (i, cue) in s.cues.indexed)
                      ListTile(
                        leading: Text(
                          number(i + 1),
                          style: display.copyWith(color: muted, fontSize: 18),
                        ),
                        title: Text(cue.name),
                        subtitle: Text(d.scene(cue.scene).name, style: small),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Edit ${cue.name}',
                          onSelected: (action) async {
                            if (action == 'up') {
                              d.reorder(s, i, i - 1);
                              return;
                            }
                            if (action == 'down') {
                              d.reorder(s, i, i + 1);
                              return;
                            }
                            if (action == 'remove') {
                              s.cues.removeAt(i);
                              d.changed();
                              return;
                            }
                            final updated = await cueDialog(context, d, cue);
                            if (updated != null) {
                              s.cues[i] = updated;
                              d.changed();
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit cue'),
                            ),
                            if (i > 0)
                              const PopupMenuItem(
                                value: 'up',
                                child: Text('Move up'),
                              ),
                            if (i < s.cues.length - 1)
                              const PopupMenuItem(
                                value: 'down',
                                child: Text('Move down'),
                              ),
                            const PopupMenuItem(
                              value: 'remove',
                              child: Text('Remove cue'),
                            ),
                          ],
                        ),
                      ),
                    if (s.cues.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: Text('Add a saved scene as the first cue.'),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          if (s.cues.isNotEmpty)
                            TextButton.icon(
                              onPressed: () => previewSong(context, d, s),
                              icon: const Icon(Icons.play_circle_outline),
                              label: const Text('Play song preview'),
                            ),
                          TextButton.icon(
                            onPressed: () async {
                              final cue = await cueDialog(context, d, null);
                              if (cue != null) {
                                s.cues.add(cue);
                                d.changed();
                              }
                            },
                            icon: const Icon(Icons.add),
                            label: const Text('Add cue'),
                          ),
                          TextButton(
                            onPressed: () async {
                              final n = await nameDialog(
                                context,
                                'Rename song',
                                initial: s.name,
                              );
                              if (n != null) {
                                s.name = n;
                                d.changed();
                              }
                            },
                            child: const Text('Rename song'),
                          ),
                          if (d.selected != s.id)
                            OutlinedButton(
                              onPressed: () => d.chooseSong(s),
                              child: const Text('Use for Live'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

Future<Cue?> cueDialog(BuildContext c, Desk d, Cue? cue) {
  var scene = cue?.scene ?? d.scenes.first.id, name = cue?.name ?? '';
  return showDialog<Cue>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: Text(cue == null ? 'Add cue' : 'Edit cue'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: name,
                autofocus: false,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Cue name'),
                onChanged: (v) => refresh(() => name = v.trim()),
              ),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: scene,
                decoration: const InputDecoration(labelText: 'Saved scene'),
                items: [
                  for (final s in d.scenes)
                    DropdownMenuItem(
                      value: s.id,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 58,
                            child: SceneColours(s.lamps, d.patch),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                onChanged: (v) => refresh(() => scene = v!),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: name.isEmpty
                ? null
                : () =>
                      Navigator.pop(ctx, Cue(cue?.id ?? newId(), name, scene)),
            child: const Text('Save cue'),
          ),
        ],
      ),
    ),
  );
}
