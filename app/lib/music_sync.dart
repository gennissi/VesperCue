import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:record/record.dart';

import 'beat_detector.dart';
import 'desk.dart';
import 'effects.dart';
import 'models.dart';
import 'stage.dart';
import 'style.dart';

enum _Action { cues, effect, listen }

class MusicSync extends StatefulWidget {
  const MusicSync({
    super.key,
    required this.desk,
    required this.song,
    this.openMic = AudioRecorder.new,
  });
  final Desk desk;
  final Song song;
  final AudioRecorder Function() openMic;

  @override
  State<MusicSync> createState() => _MusicSyncState();
}

class _MusicSyncState extends State<MusicSync> with WidgetsBindingObserver {
  AudioRecorder? mic;
  StreamSubscription<Uint8List>? input;
  StreamSubscription<RecordState>? micState;
  BeatDetector detector = BeatDetector();
  final meterClock = Stopwatch();
  double level = 0;
  int beats = 0;
  bool listening = false, closing = false, sending = false;
  String? message;
  _Action action = _Action.cues;
  LightEffect effect = LightEffect.swap;
  late final fixtures = {
    for (var i = 0; i < desk.patch.length && i < 2; i++) i,
  };
  int effectDivision = 2, frame = 0, brightness = 40;
  double sensitivity = .5;
  bool tapped = false, held = false, pulse = false;
  int? tapBpm;
  final taps = BeatTempo();
  Timer? clock, pulseOff;
  bool get running => listening || clock != null;
  int get division =>
      action == _Action.effect ? effectDivision : song.beatsPerCue;
  bool get outputReady =>
      desk.canSend &&
      !desk.blackout &&
      (action == _Action.effect ? fixtures.isNotEmpty : song.cues.isNotEmpty);
  void beat(int count) {
    pulseOff?.cancel();
    setState(() => pulse = true);
    pulseOff = Timer(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => pulse = false);
    });
    if (action == _Action.listen || held) return;
    beats += count;
    if (beats >= division) {
      beats %= division;
      unawaited(nextCue());
    }
  }

  Future<void> toggleHold() async {
    setState(() {
      held = !held;
      beats = 0;
    });
    final elapsed = desk.previewClock.elapsedMilliseconds;
    if (!held ||
        !desk.canSend ||
        desk.blackout ||
        elapsed >= desk.previewDuration) {
      return;
    }
    final fraction = elapsed / desk.previewDuration;
    final look = [
      for (final (i, lamp) in desk.lamps.indexed)
        Lamp.mix(desk.previewFrom[i], lamp, fraction),
    ];
    await desk.output(look, desk.activeCue, '', time: 0, persist: false);
  }

  void tapTempo() {
    final now = DateTime.now().millisecondsSinceEpoch;
    taps.record(now);
    setState(() => tapBpm = taps.bpmAt(now));
    if (clock != null && tapBpm != null) startClock();
  }

  void startClock() {
    if (tapBpm == null) return;
    clock?.cancel();
    setState(() {
      beats = 0;
      clock = Timer.periodic(
        Duration(milliseconds: (60000 / tapBpm!).round()),
        (_) => beat(1),
      );
    });
  }

  Desk get desk => widget.desk;
  Song get song => widget.song;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    desk.addListener(checkDesk);
  }

  void checkDesk() {
    if ((mic != null || clock != null) &&
        action != _Action.listen &&
        (!desk.online || desk.blackout)) {
      unawaited(stop());
    }
  }

  Future<void> start() async {
    if (mic != null || closing || (action != _Action.listen && !outputReady)) {
      return;
    }
    final recorder = widget.openMic();
    setState(() {
      mic = recorder;
      message = null;
    });
    try {
      final allowed = await recorder.hasPermission();
      if (mic != recorder) return;
      if (!allowed) {
        await stop(
          reason: 'Allow microphone access in device settings, then tap Start listening.',
        );
        return;
      }
      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          numChannels: 1,
          sampleRate: BeatDetector.sampleRate,
          streamBufferSize: 1024,
        ),
      );
      if (!mounted || mic != recorder) return;
      detector = BeatDetector()..sensitivity = sensitivity;
      meterClock
        ..reset()
        ..start();
      setState(() {
        listening = true;
        beats = 0;
      });
      input = stream.listen(
        (chunk) {
          if (mic == recorder) onSamples(chunk);
        },
        onError: (_) => endInput(recorder),
        onDone: () => endInput(recorder),
      );
      micState = recorder.onStateChanged().listen((state) {
        if (state != RecordState.record) endInput(recorder);
      }, onError: (_) => endInput(recorder));
    } catch (_) {
      if (mic == recorder) {
        await stop(
          reason:
              'Could not start the microphone. Check the input and try again.',
        );
      }
    }
  }

  void endInput(AudioRecorder recorder) {
    if (mic == recorder) {
      unawaited(
        stop(
          reason: 'Microphone input ended. Tap Start listening to reconnect.',
        ),
      );
    }
  }

  void onSamples(Uint8List chunk) {
    final count = detector.add(chunk);
    if (count > 0) beat(count);
    if (count > 0 || meterClock.elapsedMilliseconds >= 100) {
      meterClock.reset();
      setState(() => level = detector.level);
    }
  }

  Future<void> nextCue() async {
    if (sending ||
        !running ||
        held ||
        action == _Action.listen ||
        !desk.canSend ||
        desk.blackout ||
        (action == _Action.cues && song.cues.isEmpty)) {
      return;
    }
    sending = true;
    final source = mic;
    try {
      if (action == _Action.effect) {
        final bpm = tapped ? tapBpm : detector.bpm;
        final ms = (60000 * division / (bpm ?? 120)).round();
        final selected = fixtures.toList()..sort();
        await desk.output(
          effect.frame(
            desk.lamps,
            selected,
            frame++,
            0xff0000,
            0x0040ff,
            brightness,
          ),
          desk.activeCue,
          '',
          time: effect.smooth ? ms : 0,
          persist: false,
        );
      } else {
        final index = song.cues.indexWhere((c) => c.id == desk.activeCue);
        final cue = song.cues[(index + 1) % song.cues.length];
        await desk.output(desk.scene(cue.scene).lamps, cue.id, cue.scene);
      }
      if (mounted && mic == source && desk.error != null) {
        await stop(reason: desk.error);
      }
    } finally {
      sending = false;
    }
  }

  Future<void> stop({String? reason}) async {
    final recorder = mic;
    clock?.cancel();
    clock = null;
    pulseOff?.cancel();
    pulse = false;
    held = false;
    beats = 0;
    frame = 0;
    if (recorder == null) {
      if (mounted) setState(() => message = reason);
      return;
    }
    mic = null;
    closing = true;
    listening = false;
    meterClock.stop();
    level = 0;
    beats = 0;
    message = reason;
    if (mounted) setState(() {});
    final samples = input, states = micState;
    input = null;
    micState = null;
    try {
      await Future.wait([
        if (samples != null) samples.cancel(),
        if (states != null) states.cancel(),
        recorder.dispose(),
      ]);
    } catch (_) {
      message ??= 'Microphone disconnected.';
    } finally {
      if (mounted) setState(() => closing = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(stop());
    }
  }

  @override
  void dispose() {
    clock?.cancel();
    pulseOff?.cancel();
    desk.removeListener(checkDesk);
    WidgetsBinding.instance.removeObserver(this);
    final recorder = mic;
    mic = null;
    input?.cancel();
    micState?.cancel();
    recorder?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: desk,
    builder: (context, _) {
      final cue = song.cues.where((c) => c.id == desk.activeCue).firstOrNull;
      final size = MediaQuery.sizeOf(context);
      final landscape = size.width >= 900 && size.width > size.height;
      final modes = _SyncChoices(
        expanded: landscape,
        children: [
          for (final (v, label) in [
            (_Action.cues, 'Advance cues'),
            (_Action.effect, 'Run an effect'),
            (_Action.listen, 'Listen only'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: action == v,
              onSelected: closing || sending
                  ? null
                  : (_) {
                      setState(() {
                        action = v;
                        held = false;
                        beats = 0;
                        frame = 0;
                      });
                      if (v != _Action.listen && !outputReady) {
                        stop();
                      }
                    },
            ),
        ],
      );
      final sources = _SyncChoices(
        expanded: landscape,
        children: [
          for (final value in [false, true])
            ChoiceChip(
              label: Text(value ? 'Tap tempo' : 'Microphone'),
              selected: tapped == value,
              onSelected: mic != null || clock != null || closing
                  ? null
                  : (_) => setState(() {
                      tapped = value;
                      beats = 0;
                    }),
            ),
        ],
      );
      final settings = Box(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!landscape) ...[modes, sources],
            if (action == _Action.effect) ...[
              DropdownButton<LightEffect>(
                value: effect,
                isExpanded: true,
                items: [
                  for (final e in LightEffect.values)
                    DropdownMenuItem(value: e, child: Text(e.label)),
                ],
                onChanged: (e) {
                  if (e != null) {
                    setState(() {
                      effect = e;
                      frame = 0;
                    });
                  }
                },
              ),
              Wrap(
                spacing: 4,
                children: [
                  for (final (i, f) in desk.patch.indexed)
                    FilterChip(
                      label: Text(f.name),
                      selected: fixtures.contains(i),
                      onSelected: running
                          ? null
                          : (yes) => setState(() {
                              if (yes) {
                                fixtures.add(i);
                              } else {
                                fixtures.remove(i);
                              }
                            }),
                    ),
                ],
              ),
              Text('Effect brightness · $brightness%'),
              Slider(
                value: brightness.toDouble(),
                max: 100,
                divisions: 100,
                onChanged: (v) => setState(() => brightness = v.round()),
              ),
            ],
          ],
        ),
      );
      final playback = Box(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!tapped) ...[
              Text('Microphone sensitivity · ${(sensitivity * 100).round()}%'),
              Slider(
                value: sensitivity,
                onChanged: (v) => setState(() {
                  sensitivity = v;
                  detector.sensitivity = v;
                }),
              ),
            ] else
              OutlinedButton.icon(
                icon: const Icon(Icons.touch_app),
                onPressed: tapTempo,
                label: const Text('Tap the beat'),
              ),
            Row(
              children: [
                Icon(Icons.circle, color: pulse ? orange : muted, size: 18),
                const SizedBox(width: 8),
                Text(
                  '${(tapped ? tapBpm : detector.bpm)?.toString() ?? '—'} BPM',
                  style: heading(landscape ? 34 : 21),
                ),
              ],
            ),
            Text(
              action == _Action.listen
                  ? 'Soundcheck · lights hold their current look'
                  : listening
                  ? 'Listening for beats'
                  : tapped
                  ? 'Tap at least twice to set the tempo.'
                  : 'Listen to the music in the room.',
              style: small,
            ),
            const SizedBox(height: 12),
            if (!tapped)
              LinearProgressIndicator(
                value: level,
                minHeight: 7,
                color: green,
                backgroundColor: line,
                semanticsLabel: 'Microphone input level',
              ),
            const SizedBox(height: 14),
            Text(
              action == _Action.effect
                  ? 'Beats per effect step'
                  : 'Beats per cue',
              style: heading(18),
            ),
            const SizedBox(height: 6),
            _SyncChoices(
              expanded: landscape,
              children: [
                for (final n in [1, 2, 4, 8])
                  ChoiceChip(
                    label: Text('$n'),
                    selected: n == division,
                    onSelected: (_) {
                      setState(() {
                        if (action == _Action.effect) {
                          effectDivision = n;
                        } else {
                          song.beatsPerCue = n;
                        }
                        beats = 0;
                      });
                      desk.changed();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (running && action != _Action.listen)
              Text('Beats · $beats / $division', style: small),
            Text('Current cue · ${cue?.name ?? 'Manual look'}', style: small),
            const SizedBox(height: 10),
            if (running && action != _Action.listen)
              OutlinedButton(
                onPressed: desk.canSend ? toggleHold : null,
                child: Text(held ? 'Resume' : 'Hold'),
              ),
            FilledButton.icon(
              onPressed: closing
                  ? null
                  : mic != null || clock != null
                  ? () => stop()
                  : action == _Action.listen || outputReady
                  ? tapped
                        ? (tapBpm != null ? startClock : null)
                        : start
                  : null,
              icon: Icon(
                running
                    ? Icons.stop
                    : tapped
                    ? Icons.play_arrow
                    : Icons.mic,
              ),
              label: Text(
                tapped
                    ? (running ? 'Stop tempo' : 'Start tempo')
                    : listening
                    ? 'Stop listening'
                    : mic != null
                    ? 'Cancel'
                    : 'Start listening',
              ),
            ),
            if (desk.blackout)
              TextButton(
                onPressed: desk.canSend
                    ? (desk.hasLook
                          ? () => desk.dark(false)
                          : desk.advanceOrRestart)
                    : null,
                child: Text(desk.hasLook ? 'Restore lights' : 'Activate cue'),
              ),
            if (message != null || desk.error != null)
              Text(message ?? desk.error!),
          ],
        ),
      );
      return Scaffold(
        appBar: AppBar(
          title: const Text('Music sync'),
          actions: [
            TextButton(
              onPressed: desk.canBlackout
                  ? () {
                      unawaited(stop());
                      unawaited(desk.dark(true));
                    }
                  : null,
              child: const Text('Blackout'),
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (ctx, box) {
              final header = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(song.name, style: heading(30)),
                  Text(
                    desk.sim ? 'Simulation' : 'Live controller',
                    style: small,
                  ),
                ],
              );
              const gap = SizedBox(height: 10);
              if (landscape) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              song.name,
                              style: heading(28),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            desk.sim ? 'Simulation' : 'Live controller',
                            style: small,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(flex: 3, child: modes),
                          const SizedBox(width: 16),
                          Expanded(flex: 2, child: sources),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: ListView(
                                padding: EdgeInsets.zero,
                                children: [
                                  StageView(desk),
                                  if (action == _Action.effect) ...[
                                    gap,
                                    settings,
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: ListView(
                                padding: EdgeInsets.zero,
                                children: [playback],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }
              if (box.maxWidth < 720) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    header,
                    gap,
                    settings,
                    gap,
                    playback,
                    gap,
                    StageView(desk),
                  ],
                );
              }
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ListView(
                        children: [header, gap, settings, gap, StageView(desk)],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(child: ListView(children: [playback])),
                  ],
                ),
              );
            },
          ),
        ),
      );
    },
  );
}

class _SyncChoices extends StatelessWidget {
  const _SyncChoices({required this.expanded, required this.children});
  final bool expanded;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    if (!expanded) return Wrap(spacing: 6, children: children);
    return Row(
      children: [
        for (final (index, item) in children.indexed) ...[
          if (index != 0) const SizedBox(width: 6),
          Expanded(
            child: Theme(
              data: Theme.of(context).copyWith(
                chipTheme: Theme.of(context).chipTheme
                    .copyWith(labelStyle: display, showCheckmark: false),
              ),
              child: item,
            ),
          ),
        ],
      ],
    );
  }
}
