import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'colour_picker.dart';
import 'desk.dart';
import 'models.dart';
import 'scene_colours.dart';
import 'stage.dart';
import 'style.dart';

enum LightEffect {
  wash('Steady wash'),
  swap('Colour swap'),
  crossfade('Crossfade'),
  chase('Forward chase'),
  reverse('Reverse chase'),
  bounce('Bounce chase'),
  wave('Colour wave'),
  rainbow('Rainbow'),
  pulse('Breathe'),
  sparkle('Twinkle'),
  flicker('Candle flicker'),
  wipe('Colour wipe'),
  marquee('Marquee'),
  disco('Disco colours'),
  flash('Flash'),
  duet('Duet swell'),
  heartbeat('Heartbeat'),
  comet('Comet trail'),
  ripple('Centre ripple'),
  staircase('Staircase'),
  afterglow('Afterglow'),
  ocean('Ocean tide'),
  aurora('Aurora'),
  echo('Echo pulse'),
  relay('Colour relay'),
  ribbon('Pastel ribbon'),
  sunrise('Sunrise'),
  embers('Embers'),
  accent('Offbeat accents');

  const LightEffect(this.label);
  final String label;
  bool get smooth => [
    crossfade,
    wave,
    rainbow,
    pulse,
    flicker,
    duet,
    comet,
    ripple,
    afterglow,
    ocean,
    aurora,
    ribbon,
    sunrise,
    embers,
  ].contains(this);

  List<Lamp> frame(
    List<Lamp> base,
    List<int> selected,
    int step,
    int a,
    int b,
    int intensity,
  ) {
    final result = List.of(base);
    final n = selected.length;
    if (n == 0) return result;
    final random = math.Random(step);
    final sparkleIndex = random.nextInt(n);
    final period = math.max(1, 2 * n - 2);
    for (var pos = 0; pos < n; pos++) {
      var rgb = a, level = intensity;
      switch (this) {
        case wash:
          break;
        case swap:
          rgb = (step + pos).isEven ? a : b;
        case crossfade:
          rgb = step.isEven ? a : b;
        case chase:
        case reverse:
        case bounce:
          final phase = step % period;
          final head = switch (this) {
            reverse => n - 1 - step % n,
            bounce => phase < n ? phase : period - phase,
            _ => step % n,
          };
          if (pos != head || (n == 1 && step.isOdd)) {
            rgb = b;
            level = intensity ~/ 5;
          }
        case wave:
          final t = (1 - math.cos((step / 6 + pos / n) * 2 * math.pi)) / 2;
          rgb =
              Color.lerp(
                Color(0xff000000 | a),
                Color(0xff000000 | b),
                t,
              )!.toARGB32() &
              0xffffff;
        case rainbow:
          rgb =
              HSVColor.fromAHSV(
                1,
                (step * 30 + pos * 360 / n) % 360,
                .9,
                1,
              ).toColor().toARGB32() &
              0xffffff;
        case pulse:
          level = step.isEven ? intensity : (intensity * .12).round();
        case sparkle:
          final lit = n == 1 ? step.isEven : pos == sparkleIndex;
          rgb = lit ? b : a;
          level = lit ? intensity : intensity ~/ 5;
        case flicker:
          rgb =
              Color.lerp(
                Color(0xff000000 | a),
                Color(0xff000000 | b),
                random.nextDouble() * .35,
              )!.toARGB32() &
              0xffffff;
          level = (intensity * (.45 + .55 * random.nextDouble())).round();
        case wipe:
          final filled = step % (n + 1);
          rgb = pos < filled ? a : b;
        case marquee:
          if ((pos + step) % 3 != 0) {
            rgb = b;
            level = intensity ~/ 4;
          }
        case disco:
          rgb =
              HSVColor.fromAHSV(
                1,
                random.nextDouble() * 360,
                1,
                1,
              ).toColor().toARGB32() &
              0xffffff;
        case duet:
          rgb = pos.isEven ? a : b;
          level =
              (intensity *
                      (.55 +
                          .45 * math.cos((step / 8 + pos * .5) * 2 * math.pi)))
                  .round();
        case heartbeat:
          final phase = step % 8;
          level = phase == 0
              ? intensity
              : phase == 2
              ? (intensity * .7).round()
              : intensity ~/ 12;
        case comet:
          final distance = (step - pos) % math.max(n, 3);
          rgb = distance == 0 ? a : b;
          level = (intensity * math.pow(.48, distance)).round();
        case ripple:
          final radius = (pos - (n - 1) / 2).abs();
          final t =
              (1 +
                  math.cos(
                    (step / 8 - radius / math.max(n, 2)) * 2 * math.pi,
                  )) /
              2;
          rgb =
              Color.lerp(
                Color(0xff000000 | a),
                Color(0xff000000 | b),
                t,
              )!.toARGB32() &
              0xffffff;
          level = (intensity * (.15 + .85 * t)).round();
        case staircase:
          level = (intensity * ((pos + step) % 5 + 1) / 5).round();
          rgb = ((step + pos) ~/ 5).isEven ? a : b;
        case afterglow:
          final phase = (step + pos * 2) % 6;
          rgb = ((step + pos * 2) ~/ 6).isEven ? a : b;
          level = (intensity * math.pow(.70, phase)).round();
        case ocean:
        case aurora:
          final t = (1 + math.sin((step / 12 + pos / n) * 2 * math.pi)) / 2;
          final hue = this == ocean ? 178 + 40 * t : 120 + 145 * t;
          rgb =
              HSVColor.fromAHSV(
                1,
                hue,
                this == ocean ? 0.86 : .65,
                1,
              ).toColor().toARGB32() &
              0xffffff;
          level = (intensity * (this == ocean ? 0.40 + .60 * t : .70 + .30 * t))
              .round();
        case echo:
          final phase = (step - pos * 2) % 8;
          rgb = phase < 3 ? a : b;
          level =
              (intensity *
                      const [1.0, .45, .15, .72, .32, .12, .06, .04][phase])
                  .round();
        case relay:
          final phase = (step ~/ 2) % math.max(n, 2);
          final lead = pos == phase;
          rgb = (lead == ((step ~/ (2 * math.max(n, 2))).isEven)) ? a : b;
          level = lead
              ? intensity
              : step.isOdd
              ? intensity ~/ 2
              : intensity ~/ 6;
        case ribbon:
          final hue = (step * 15 + pos * 150 / n) % 360;
          rgb =
              HSVColor.fromAHSV(1, hue, .4, 1).toColor().toARGB32() & 0xffffff;
        case sunrise:
          final sun = (1 - math.cos((step + pos * 3) / 16 * 2 * math.pi)) / 2;
          rgb =
              Color.lerp(
                const Color(0xff962446),
                const Color(0xffffd886),
                sun,
              )!.toARGB32() &
              0xffffff;
          level = (intensity * (.18 + .82 * sun)).round();
        case embers:
          final heat = random.nextDouble();
          rgb =
              Color.lerp(
                const Color(0xffb21600),
                const Color(0xffffab22),
                heat,
              )!.toARGB32() &
              0xffffff;
          level = (intensity * (.2 + .8 * heat * heat)).round();
        case accent:
          final phase = (step + pos * 2) % 8;
          rgb = phase < 4 ? a : b;
          level =
              (intensity *
                      const [.35, 1.0, .25, .65, .35, .75, .15, 1.0][phase])
                  .round();
        case flash:
          level = step.isEven ? intensity : 0;
      }
      result[selected[pos]] = Lamp(rgb, level);
    }
    return result;
  }
}

enum EffectBank {
  colour('Colour', [
    LightEffect.swap,
    LightEffect.wash,
    LightEffect.crossfade,
    LightEffect.rainbow,
    LightEffect.wave,
    LightEffect.wipe,
    LightEffect.ribbon,
  ]),
  movement('Movement', [
    LightEffect.chase,
    LightEffect.reverse,
    LightEffect.bounce,
    LightEffect.comet,
    LightEffect.ripple,
    LightEffect.marquee,
    LightEffect.relay,
  ]),
  rhythm('Rhythm', [
    LightEffect.pulse,
    LightEffect.duet,
    LightEffect.heartbeat,
    LightEffect.staircase,
    LightEffect.flash,
    LightEffect.disco,
    LightEffect.echo,
    LightEffect.accent,
  ]),
  atmosphere('Atmosphere', [
    LightEffect.ocean,
    LightEffect.aurora,
    LightEffect.sparkle,
    LightEffect.flicker,
    LightEffect.afterglow,
    LightEffect.sunrise,
    LightEffect.embers,
  ]);

  const EffectBank(this.label, this.patterns);
  final String label;
  final List<LightEffect> patterns;
}

class EffectsScreen extends StatefulWidget {
  const EffectsScreen(this.d, {super.key});
  final Desk d;
  @override
  State<EffectsScreen> createState() => _EffectsScreenState();
}

class _EffectsScreenState extends State<EffectsScreen>
    with WidgetsBindingObserver {
  Desk get d => widget.d;
  late final selected = {...d.indices};
  LightEffect effect = LightEffect.swap;
  int a = 0xff0000, b = 0x0040ff, bpm = 90, intensity = 50, step = 0, token = 0;
  bool playing = false;
  Timer? timer;
  String last = '', boot = '';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    token++;
    timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && playing) stop();
  }

  void stop() {
    token++;
    timer?.cancel();
    setState(() => playing = false);
  }

  void start() {
    if (playing || selected.isEmpty || !d.canSend) return;
    last = d.last;
    boot = d.boot;
    step = 0;
    setState(() => playing = true);
    unawaited(tick(++token));
  }

  Future<void> tick(int generation) async {
    if (!mounted || generation != token) return;
    if (!d.canSend ||
        d.last != last ||
        d.boot != boot ||
        (step > 0 && d.blackout)) {
      stop();
      return;
    }
    final interval = (60000 / bpm).round();
    final clock = Stopwatch()..start();
    final targets = selected.toList()..sort();
    final values = effect.frame(d.lamps, targets, step++, a, b, intensity);
    await d.output(
      values,
      d.activeCue,
      '',
      persist: false,
      time: effect.smooth ? interval : 0,
    );
    if (!mounted || generation != token) return;
    if (!d.online ||
        d.error != null ||
        d.blackout ||
        d.boot != boot ||
        d.last == last) {
      stop();
      return;
    }
    last = d.last;
    if (effect == LightEffect.wash) {
      stop();
      return;
    }
    timer = Timer(
      Duration(milliseconds: math.max(1, interval - clock.elapsedMilliseconds)),
      () => tick(generation),
    );
  }

  Future<void> colour(bool first) async {
    final rgb = await pickColor(
      context,
      [Lamp(first ? a : b, 100)],
      [Fixture('Effect colour', 1)],
      [0],
      first ? 'Colour A' : 'Colour B',
    );
    if (rgb != null && mounted) {
      setState(() {
        if (first) {
          a = rgb;
        } else {
          b = rgb;
        }
      });
    }
  }

  EffectBank bank = EffectBank.colour;
  static const savedKey = 'effects.quickLooks.v1';

  Future<void> saveQuickLook() async {
    final name = await nameDialog(
      context,
      'Save favourite',
      initial: effect.label,
      label: 'Look name',
    );
    if (name == null || !mounted) return;
    final looks = readLooks();
    looks[name] = {
      'pattern': effect.name,
      'a': a,
      'b': b,
      'speed': bpm,
      'brightness': intensity,
    };
    final saved = await d.prefs.setString(savedKey, jsonEncode(looks));
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(saved ? 'Saved $name' : 'Could not save favourite.'),
      ),
    );
  }

  Map<String, dynamic> readLooks() {
    final raw = d.prefs.getString(savedKey);
    return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
  }

  void recallQuickLook(Map<String, dynamic> look) {
    final pattern = LightEffect.values.byName(look['pattern']);
    setState(() {
      effect = pattern;
      bank = EffectBank.values.firstWhere(
        (category) => category.patterns.contains(pattern),
      );
      a = look['a'];
      b = look['b'];
      bpm = look['speed'];
      intensity = look['brightness'];
      step = 0;
    });
  }

  Future<void> chooseFixtures() async {
    final draft = {...selected};
    final choice = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: const Text('Effect fixtures'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final (name, indices) in [
                        (
                          'All fixtures',
                          List.generate(d.patch.length, (i) => i),
                        ),
                        (
                          'First pair',
                          [
                            for (
                              var i = 0;
                              i < math.min(2, d.patch.length);
                              i++
                            )
                              i,
                          ],
                        ),
                        ...d.groups.entries.map((g) => (g.key, g.value)),
                      ])
                        ActionChip(
                          label: Text(name),
                          onPressed: () => refresh(() {
                            draft.clear();
                            draft.addAll(indices);
                          }),
                        ),
                    ],
                  ),
                  for (final (i, f) in d.patch.indexed)
                    CheckboxListTile(
                      value: draft.contains(i),
                      title: Text(f.name),
                      subtitle: Text('DMX ${f.start}'),
                      onChanged: (on) => refresh(() {
                        if (on == true) {
                          draft.add(i);
                        } else {
                          draft.remove(i);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: draft.isEmpty ? null : () => Navigator.pop(ctx, draft),
              child: const Text('Use fixtures'),
            ),
          ],
        ),
      ),
    );
    if (choice != null && mounted) {
      setState(() {
        selected.clear();
        selected.addAll(choice);
      });
    }
  }

  Widget patternBank() => Box(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Patterns', style: heading(23)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 5,
          children: [
            for (final category in EffectBank.values)
              ChoiceChip(
                label: Text(category.label),
                selected: bank == category,
                onSelected: (_) => setState(() => bank = category),
              ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (_, box) {
            final cols =
                box.maxWidth >= 310 &&
                    MediaQuery.textScalerOf(context).scale(14) < 21
                ? 2
                : 1;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final pattern in bank.patterns)
                  SizedBox(
                    width: (box.maxWidth - (cols - 1) * 8) / cols,
                    child: Semantics(
                      selected: pattern == effect,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          backgroundColor: pattern == effect
                              ? selectedPanel
                              : paper,
                          side: BorderSide(
                            color: pattern == effect ? orange : line,
                          ),
                        ),
                        onPressed: () => setState(() {
                          effect = pattern;
                          step = 0;
                        }),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pattern.label, style: display),
                            const SizedBox(height: 7),
                            Row(
                              children: [
                                for (var i = 0; i < 8; i++)
                                  Expanded(
                                    child: Container(
                                      height: 6,
                                      margin: const EdgeInsets.only(right: 2),
                                      color: patternSample(pattern, i),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );

  Color patternSample(LightEffect pattern, int phase) {
    final sample = pattern
        .frame(const [Lamp(0, 0), Lamp(0, 0)], [0, 1], phase, a, b, 100)
        .first;
    return Color.lerp(paper, sample.color, sample.level / 100)!;
  }

  Widget mixControls() => Box(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(effect.label, style: heading(24))),
            PopupMenuButton<String>(
              tooltip: 'Favourites',
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmarks_outlined, size: 18),
                    SizedBox(width: 6),
                    Text('Favourites'),
                  ],
                ),
              ),
              onSelected: (name) {
                if (name.isEmpty) {
                  saveQuickLook();
                } else {
                  final look = readLooks()[name];
                  if (look != null) recallQuickLook(look);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: '',
                  child: Text('Save current look…'),
                ),
                for (final name in readLooks().keys)
                  PopupMenuItem(value: name, child: Text(name)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.lightbulb_outline),
          label: Text('Fixtures · ${selected.length} of ${d.patch.length}'),
          onPressed: playing ? null : chooseFixtures,
        ),
        if (![
          LightEffect.rainbow,
          LightEffect.disco,
          LightEffect.ocean,
          LightEffect.aurora,
          LightEffect.ribbon,
          LightEffect.sunrise,
          LightEffect.embers,
        ].contains(effect))
          Wrap(
            spacing: 6,
            children: [
              for (final first in [true, false])
                if (first ||
                    ![
                      LightEffect.wash,
                      LightEffect.flash,
                      LightEffect.pulse,
                      LightEffect.heartbeat,
                    ].contains(effect))
                  OutlinedButton.icon(
                    icon: Icon(
                      Icons.circle,
                      color: Color(0xff000000 | (first ? a : b)),
                    ),
                    onPressed: () => colour(first),
                    label: Text(
                      'Colour ${first ? 'A' : 'B'} · ${colourLabel(first ? a : b)}',
                    ),
                  ),
              if (![
                LightEffect.wash,
                LightEffect.flash,
                LightEffect.pulse,
                LightEffect.heartbeat,
              ].contains(effect))
                IconButton(
                  tooltip: 'Swap colours A and B',
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: () => setState(() {
                    final oldA = a;
                    a = b;
                    b = oldA;
                  }),
                ),
            ],
          ),
        if (effect != LightEffect.wash) ...[
          Text('Speed · $bpm steps/min', style: display),
          Slider(
            value: bpm.toDouble(),
            min: 20,
            max: 180,
            divisions: 160,
            onChanged: (v) => setState(() => bpm = v.round()),
          ),
        ],
        Text('Brightness · $intensity%', style: display),
        Slider(
          value: intensity.toDouble(),
          max: 100,
          divisions: 100,
          onChanged: (v) => setState(() => intensity = v.round()),
        ),
        if (d.error != null) Text(d.error!),
        if (!d.online)
          TextButton(onPressed: d.sync, child: const Text('Reconnect')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Lighting effects'),
      actions: [
        ListenableBuilder(
          listenable: d,
          builder: (_, _) => TextButton(
            onPressed: d.canBlackout
                ? () {
                    stop();
                    d.dark(true);
                  }
                : null,
            child: const Text('Blackout'),
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: ListenableBuilder(
          listenable: d,
          builder: (_, _) => FilledButton.icon(
            icon: Icon(playing ? Icons.stop : Icons.play_arrow),
            label: Text(playing ? 'Stop and hold' : 'Start effect'),
            onPressed: playing
                ? stop
                : d.canSend && selected.isNotEmpty
                ? start
                : null,
          ),
        ),
      ),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: d,
        builder: (_, _) => LayoutBuilder(
          builder: (_, box) {
            final monitor = IgnorePointer(child: StageView(d));
            final status = Text(
              d.sim
                  ? 'Simulation'
                  : d.online
                  ? 'Live controller'
                  : 'Controller offline',
              style: small,
            );
            final wide = box.maxWidth >= 720;
            if (!wide) {
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  status,
                  patternBank(),
                  const SizedBox(height: 8),
                  mixControls(),
                  monitor,
                ],
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: ListView(children: [patternBank()])),
                  const SizedBox(width: 14),
                  Expanded(
                    child: ListView(
                      children: [
                        status,
                        mixControls(),
                        const SizedBox(height: 10),
                        monitor,
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}
