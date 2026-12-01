import 'package:flutter/material.dart';

import 'desk.dart';
import 'effects.dart';
import 'service.dart';
import 'models.dart';
import 'style.dart';
import 'stage.dart';
import 'colour_picker.dart';
import 'scene_player.dart';
import 'music_sync.dart';
import 'scene_colours.dart';

class LiveScreen extends StatefulWidget {
  final Desk d;
  const LiveScreen(this.d, {super.key});
  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  double? level, fade, master;
  Future<void> chooseColour() async {
    final d = widget.d;
    final original = List.of(d.controlLamps);
    final cue = d.activeCue, scene = d.activeScene, boot = d.boot;
    final indices = d.indices.toList();
    Future<void>? pending;
    int? preview;
    final rgb = await pickColor(
      context,
      original,
      d.patch,
      d.indices,
      d.namedGroup ??
          (d.group == Group.single
              ? d.patch[d.focus].name
              : '${d.group.title} · ${d.indices.length} fixtures'),
      onPreview: (value) {
        if (!d.canAdjust || d.boot != boot || d.activeCue != cue) return;
        preview = value;
        pending = d.adjust(color: value, fadeMs: 0);
      },
    );
    await pending;
    if (!mounted ||
        !d.canAdjust ||
        d.error != null ||
        d.boot != boot ||
        d.activeCue != cue) {
      return;
    }
    if (rgb != null) {
      if (preview != rgb) await d.adjust(color: rgb, fadeMs: 0);
    } else if (preview != null &&
        indices.every((i) => d.lamps[i].rgb == preview)) {
      await d.output(original, cue, scene, time: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d,
        first = d.controlLamps[d.indices.first],
        locked = !d.canAdjust;
    final mixed = d.indices.any((i) => d.controlLamps[i].level != first.level);
    final mixedColour = d.indices.any(
      (i) => d.controlLamps[i].rgb != first.rgb,
    );
    final active = d.index < 0 ? null : d.song.cues[d.index];
    final scene = d.scenes.where((s) => s.id == d.activeScene).firstOrNull;
    final tablet = MediaQuery.sizeOf(context).width >= 720;
    final effectsButton = TextButton.icon(
      icon: const Icon(Icons.auto_awesome),
      label: const Text('Effects'),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => EffectsScreen(d)),
      ),
    );
    final title = Row(
      children: [
        Expanded(child: Text('Live console', style: heading(36))),
        if (tablet) effectsButton,
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: d.blackout ? green : ink,
            visualDensity: VisualDensity.compact,
          ),
          onPressed: d.canBlackout ? () => d.dark(true) : null,
          icon: const Icon(Icons.power_settings_new, size: 16),
          label: const Text('Blackout'),
        ),
      ],
    );
    final monitor = <Widget>[
      const SizedBox(height: 12),
      StageView(d),
      const SizedBox(height: 12),
    ];
    final currentCue = Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.music_note_rounded, size: 16, color: muted),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  d.song.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                'Cue ${number(d.index + 1)} / ${number(d.song.cues.length)}',
                style: small,
              ),
            ],
          ),
          const SizedBox(height: 9),
          AnimatedSwitcher(
            duration: motion(context, 180),
            layoutBuilder: (child, prev) => Stack(
              alignment: Alignment.centerLeft,
              children: [...prev, ?child],
            ),
            child: Text(
              d.blackout
                  ? 'Blacked out'
                  : active?.name ?? scene?.name ?? 'Manual look',
              key: ValueKey((d.activeCue, d.activeScene, d.blackout)),
              style: heading(29),
            ),
          ),
          if (active != null || d.blackout)
            Text(
              d.blackout ? 'Output is dark' : scene?.name ?? 'Manual look',
              style: small,
            ),
          Wrap(
            children: [
              if (!tablet) effectsButton,
              TextButton.icon(
                label: const Text('Performance mode'),
                icon: const Icon(Icons.fullscreen),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => Performance(d)),
                ),
              ),
              TextButton.icon(
                onPressed: () => previewSong(context, d, d.song),
                icon: const Icon(Icons.play_circle_outline, size: 18),
                label: const Text('Play song preview'),
              ),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => MusicSync(desk: d, song: d.song),
                  ),
                ),
                icon: const Icon(Icons.graphic_eq, size: 18),
                label: const Text('Music sync'),
              ),
            ],
          ),
          if (d.song.cues.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (d.index + 1) / d.song.cues.length,
                  minHeight: 4,
                  color: orange,
                  backgroundColor: line,
                ),
              ),
            ),
        ],
      ),
    );
    final controls = <Widget>[
      SectionTitle(
        'Fixture controls',
        action: Text('${d.indices.length} selected', style: small),
      ),
      LayoutBuilder(
        builder: (c, b) => Wrap(
          spacing: 5,
          runSpacing: 4,
          children: [
            for (final g in Group.values)
              ChoiceChip(
                label: Text(
                  g.title,
                  style: TextStyle(
                    color: d.namedGroup == null && d.group == g
                        ? Colors.white
                        : ink,
                  ),
                ),
                selected: d.namedGroup == null && d.group == g,
                onSelected: (_) => d.select(g),
                showCheckmark: false,
              ),
            for (final name in d.groups.keys)
              ChoiceChip(
                label: Text(name),
                selected: d.namedGroup == name,
                onSelected: (_) {
                  d.selectNamed(name);
                },
              ),
          ],
        ),
      ),
      if (d.namedGroup == null && d.group == Group.single)
        Wrap(
          spacing: 6,
          children: [
            for (final (i, f) in d.patch.indexed)
              ChoiceChip(
                label: Text(
                  f.name,
                  style: TextStyle(color: d.focus == i ? Colors.white : ink),
                ),
                selected: d.focus == i,
                onSelected: (_) => d.select(Group.single, i),
                showCheckmark: false,
              ),
          ],
        ),
      const SizedBox(height: 8),
      Box(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Colour', style: heading(18))),
                TextButton.icon(
                  onPressed: locked ? null : chooseColour,
                  icon: const Icon(Icons.colorize_outlined, size: 18),
                  label: const Text('Custom colour'),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                key: const ValueKey('selected-colour'),
                color: mixedColour ? paper : first.color,
                borderRadius: BorderRadius.circular(9),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: locked ? null : chooseColour,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        if (mixedColour) ...[
                          SizedBox(
                            width: 60,
                            child: SceneColours(
                              [for (final i in d.indices) d.controlLamps[i]],
                              [for (final i in d.indices) d.patch[i]],
                            ),
                          ),
                          const SizedBox(width: 9),
                        ],
                        Expanded(
                          child: Text(
                            mixedColour
                                ? 'Mixed colours'
                                : 'Selected · ${colourLabel(first.rgb)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color:
                                  mixedColour ||
                                      first.color.computeLuminance() < .179
                                  ? Colors.white
                                  : Colors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: [
                for (final (name, rgb) in [
                  ('Lavender', 0xbe7bff),
                  ('Blue', 0x4e86ff),
                  ('Warm amber', 0xffba68),
                ])
                  ChoiceChip(
                    selected: !mixedColour && first.rgb == rgb,
                    showCheckmark: false,
                    avatar: !mixedColour && first.rgb == rgb
                        ? const Icon(Icons.check, size: 17, color: ink)
                        : Icon(
                            Icons.circle,
                            size: 14,
                            color: Color(0xff000000 | rgb),
                          ),
                    label: Text(name, style: const TextStyle(color: ink)),
                    onSelected: locked ? null : (_) => d.adjust(color: rgb),
                  ),
              ],
            ),
            const Divider(height: 25),
            Row(
              children: [
                const Icon(Icons.wb_sunny_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Brightness', style: heading(18))),
                Text(
                  mixed && level == null
                      ? 'Mixed'
                      : '${(level ?? first.level).round()}%',
                  style: small,
                ),
              ],
            ),
            Slider(
              semanticFormatterCallback: (v) => '${v.round()} percent',
              value: level ?? first.level.toDouble(),
              max: 100,
              divisions: 100,
              onChanged: locked ? null : (v) => setState(() => level = v),
              onChangeEnd: (v) {
                setState(() => level = null);
                d.adjust(level: v.round());
              },
            ),
            Row(
              children: [
                const Icon(Icons.timelapse, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Fade duration', style: heading(18))),
                Text(
                  '${((fade ?? d.fade) / 1000).toStringAsFixed(1)} s',
                  style: small,
                ),
              ],
            ),
            Slider(
              value: fade ?? d.fade.toDouble(),
              max: 5000,
              divisions: 50,
              onChanged: (v) => setState(() => fade = v),
              onChangeEnd: (v) {
                setState(() => fade = null);
                d.fade = v.round();
                d.changed();
              },
            ),
            const Divider(),
            Row(
              children: [
                Expanded(child: Text('Grand master', style: heading(18))),
                Text('${(master ?? d.grandMaster).round()}%', style: small),
              ],
            ),
            Slider(
              value: master ?? d.grandMaster.toDouble(),
              max: 100,
              divisions: 100,
              onChanged:
                  d.supportsMaster && d.canSend && !d.blackout && d.hasLook
                  ? (v) => setState(() => master = v)
                  : null,
              onChangeEnd: (v) {
                setState(() => master = null);
                d.setMaster(v.round());
              },
            ),
            if (!d.supportsMaster && !d.sim)
              const Text(
                'Controller firmware 1.4 enables the grand master.',
                style: small,
              ),
            OutlinedButton.icon(
              onPressed: !d.canSend || d.blackout
                  ? null
                  : () => saveScene(context, d),
              icon: const Icon(Icons.bookmark_add_outlined, size: 18),
              label: const Text('Save as scene'),
            ),
          ],
        ),
      ),
    ];
    final dock = Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
      child: ActionDock(d),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 720) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                child: title,
              ),
              Expanded(
                child: ListView(
                  key: const PageStorageKey('live'),
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                  children: [...monitor, currentCue, ...controls],
                ),
              ),
              dock,
            ],
          );
        }
        final panoramic = box.maxHeight > box.maxWidth && box.maxHeight > 850;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              children: [
                title,
                if (panoramic) ...monitor,
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 6,
                        child: Column(
                          children: [
                            Expanded(
                              child: ListView(
                                key: const PageStorageKey('tablet-stage'),
                                children: [
                                  if (!panoramic) ...monitor,
                                  currentCue,
                                  const SectionTitle('Cue list'),
                                  for (final (i, cue) in d.song.cues.indexed)
                                    ListTile(
                                      dense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                      leading: Text(
                                        number(i + 1),
                                        style: display.copyWith(
                                          color: i == d.index ? orange : muted,
                                        ),
                                      ),
                                      title: Text(cue.name),
                                      subtitle: Text(
                                        d.scene(cue.scene).name,
                                        style: small,
                                      ),
                                      trailing: i == d.index
                                          ? const Icon(
                                              Icons.play_arrow_rounded,
                                              color: orange,
                                            )
                                          : null,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            ActionDock(d),
                          ],
                        ),
                      ),
                      const SizedBox(width: 22),
                      const VerticalDivider(width: 1),
                      const SizedBox(width: 22),
                      Expanded(
                        flex: 5,
                        child: ListView(
                          key: const PageStorageKey('tablet-fixtures'),
                          children: controls,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ActionDock extends StatelessWidget {
  final Desk d;
  const ActionDock(this.d, {super.key});
  @override
  Widget build(BuildContext context) {
    final reset = d.next == null && d.song.cues.isNotEmpty;
    final restore = d.blackout && d.hasLook;
    final text = !d.hasLook
        ? "Activate cue"
        : restore
        ? 'Restore lights'
        : reset
        ? 'Restart song'
        : 'Next cue';
    final hint = restore
        ? 'Previous look'
        : reset
        ? d.song.cues.first.name
        : d.next?.name ?? 'Add a cue in Songs';
    final status = d.commandStatus;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (d.index > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: d.canSend && !d.blackout ? d.previousCue : null,
              icon: const Icon(Icons.skip_previous),
              label: const Text('Previous cue'),
            ),
          ),
        if (status != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Semantics(
              liveRegion: true,
              child: Text(status, style: small, textAlign: TextAlign.center),
            ),
          ),
        FilledButton(
          onPressed: !d.canSend
              ? null
              : restore
              ? () => d.dark(false)
              : d.song.cues.isNotEmpty
              ? d.advanceOrRestart
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: restore ? const Color(0xffb6dbab) : orange,
            foregroundColor: onAccent,
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
            minimumSize: const Size.fromHeight(55),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
          child: Row(
            children: [
              Icon(
                d.blackout
                    ? Icons.wb_sunny_outlined
                    : reset
                    ? Icons.replay
                    : Icons.skip_next_rounded,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, style: heading(23).copyWith(color: onAccent)),
              ),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.arrow_forward, size: 17),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> saveScene(BuildContext c, Desk d) async {
  final snapshot = List<Lamp>.of(d.controlLamps);
  var sceneName = '';
  final name = await showDialog<String>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('Save scene'),
        scrollable: true,
        content: SizedBox(
          width: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SceneColours(snapshot, d.patch, height: 32),
              const SizedBox(height: 14),
              Text('Tap a fixture to change its colour', style: small),
              const SizedBox(height: 4),
              for (final (i, lamp) in snapshot.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: lamp.color,
                  ),
                  title: Text(d.patch[i].name),
                  subtitle: Text('${colourLabel(lamp.rgb)} · ${lamp.level}%'),
                  trailing: const Icon(Icons.edit_outlined, size: 17),
                  onTap: () async {
                    FocusScope.of(ctx).unfocus();
                    final rgb = await pickColor(ctx, snapshot, d.patch, [
                      i,
                    ], d.patch[i].name);
                    if (rgb != null && ctx.mounted) {
                      refresh(() => snapshot[i] = Lamp(rgb, lamp.level));
                    }
                  },
                ),
              const SizedBox(height: 10),
              TextFormField(
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Scene name'),
                onChanged: (s) => refresh(() => sceneName = s.trim()),
                onFieldSubmitted: (s) {
                  if (s.trim().isNotEmpty) Navigator.pop(ctx, s.trim());
                },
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
            onPressed: sceneName.isEmpty
                ? null
                : () => Navigator.pop(ctx, sceneName),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (name == null) return;
  d.scenes.add(Scene(newId(), name, snapshot));
  d.changed();
  if (c.mounted) {
    ScaffoldMessenger.of(c)
        .showSnackBar(SnackBar(content: Text('Saved “$name” to Scenes.')));
  }
}
