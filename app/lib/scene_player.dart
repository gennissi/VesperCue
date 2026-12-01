import 'package:flutter/material.dart';

import 'desk.dart';
import 'models.dart';
import 'stage.dart';
import 'style.dart';

typedef _Step = ({String name, Scene scene});

void previewScene(BuildContext context, Desk desk, Scene scene) =>
    _open(context, desk, scene.name, [(name: scene.name, scene: scene)]);
void previewSong(BuildContext context, Desk desk, Song song) => _open(
  context,
  desk,
  song.name,
  [for (final cue in song.cues) (name: cue.name, scene: desk.scene(cue.scene))],
);

void _open(BuildContext context, Desk desk, String title, List<_Step> steps) {
  if (steps.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _ScenePlayer(
        title: title,
        steps: steps,
        fadeMs: desk.fade,
        names: [for (final f in desk.patch) f.name],
      ),
    ),
  );
}

// Playback only receives fixture names and saved values. It has no controller.
class _ScenePlayer extends StatefulWidget {
  final String title;
  final List<_Step> steps;
  final List<String> names;
  final int fadeMs;
  const _ScenePlayer({
    required this.title,
    required this.steps,
    required this.names,
    required this.fadeMs,
  });
  @override
  State<_ScenePlayer> createState() => _ScenePlayerState();
}

class _ScenePlayerState extends State<_ScenePlayer>
    with SingleTickerProviderStateMixin {
  static const holdMs = 3000;
  late final clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.fadeMs + holdMs),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(onStatus);
  int index = 0;
  bool finished = false;
  _Step get step => widget.steps[index];
  late List<Lamp> from = [
    for (final lamp in step.scene.lamps) Lamp(lamp.rgb, 0),
  ];
  @override
  void initState() {
    super.initState();
    clock.forward();
  }

  @override
  void dispose() {
    clock.removeStatusListener(onStatus);
    clock.dispose();
    super.dispose();
  }

  void onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (index + 1 < widget.steps.length) {
      go(index + 1);
      return;
    }
    setState(() => finished = true);
  }

  List<Lamp> frame() {
    final t = widget.fadeMs == 0 || MediaQuery.disableAnimationsOf(context)
        ? 1.0
        : (clock.value * (widget.fadeMs + holdMs) / widget.fadeMs).clamp(
            0.0,
            1.0,
          );
    return [
      for (int i = 0; i < step.scene.lamps.length; i++)
        Lamp.mix(from[i], step.scene.lamps[i], t),
    ];
  }

  void go(int next, {bool restart = false}) {
    final play = clock.isAnimating || clock.isCompleted || restart;
    final old = frame();
    setState(() {
      index = next;
      finished = false;
      from = restart
          ? [for (final lamp in step.scene.lamps) Lamp(lamp.rgb, 0)]
          : old;
      clock.value = 0;
      if (play) {
        clock.forward();
      } else {
        // A paused skip presents the selected scene immediately.
        from = List.of(step.scene.lamps);
      }
    });
  }

  void toggle() {
    if (finished) {
      go(0, restart: true);
      return;
    }
    setState(() {
      if (clock.isAnimating) {
        clock.stop();
      } else {
        clock.forward();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final single = widget.steps.length == 1;
    return Scaffold(
      appBar: AppBar(title: const Text('Offline preview')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              children: [
                Text(widget.title, style: heading(32)),
                const SizedBox(height: 14),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xff191921),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: AnimatedBuilder(
                    animation: clock,
                    builder: (context, _) {
                      final lamps = frame();
                      return Column(
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16),
                            ),
                            child: AspectRatio(
                              aspectRatio: 2.6,
                              child: RepaintBoundary(
                                key: const ValueKey('preview-beams'),
                                child: CustomPaint(
                                  painter: StagePainter(lamps, false),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                for (final (i, lamp) in lamps.indexed)
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          size: 13,
                                          color: Color.lerp(
                                            Colors.black,
                                            lamp.color,
                                            lamp.level / 100,
                                          ),
                                        ),
                                        Text(
                                          widget.names[i],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: small,
                                        ),
                                        Text('${lamp.level}%', style: small),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                if (!single)
                  Text(
                    'Cue ${index + 1} of ${widget.steps.length}',
                    style: small,
                  ),
                Text(
                  single
                      ? (finished ? 'Preview complete' : 'Scene playback')
                      : step.name,
                  style: heading(24),
                ),
                if (!single) Text(step.scene.name, style: small),
                const SizedBox(height: 14),
                AnimatedBuilder(
                  animation: clock,
                  builder: (c, _) => LinearProgressIndicator(
                    value: (index + clock.value) / widget.steps.length,
                    color: orange,
                    backgroundColor: line,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!single)
                      IconButton(
                        tooltip: 'Previous cue',
                        onPressed: index > 0 ? () => go(index - 1) : null,
                        icon: const Icon(Icons.skip_previous),
                      ),
                    FilledButton.icon(
                      onPressed: toggle,
                      icon: Icon(
                        finished
                            ? Icons.replay
                            : clock.isAnimating
                            ? Icons.pause
                            : Icons.play_arrow,
                      ),
                      label: Text(
                        finished
                            ? 'Replay'
                            : clock.isAnimating
                            ? 'Pause'
                            : 'Resume',
                      ),
                    ),
                    if (!single)
                      IconButton(
                        tooltip: 'Next preview cue',
                        onPressed: index + 1 < widget.steps.length
                            ? () => go(index + 1)
                            : null,
                        icon: const Icon(Icons.skip_next),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'On this device only · ${(widget.fadeMs / 1000).toStringAsFixed(1)} s fade · 3 s hold',
                  textAlign: TextAlign.center,
                  style: small,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
