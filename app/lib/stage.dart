import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'desk.dart';
import 'models.dart';
import 'style.dart';

class StageView extends StatefulWidget {
  final Desk desk;
  const StageView(this.desk, {super.key});
  @override
  State<StageView> createState() => _StageViewState();
}

class _StageViewState extends State<StageView>
    with SingleTickerProviderStateMixin {
  late final AnimationController fade = AnimationController(vsync: this);
  int seen = -1;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    update();
  }

  @override
  void didUpdateWidget(StageView old) {
    super.didUpdateWidget(old);
    update();
  }

  void update() {
    final d = widget.desk;
    if (seen == d.revision && !MediaQuery.disableAnimationsOf(context)) return;
    seen = d.revision;
    fade.duration = motion(context, d.previewDuration);
    if (fade.duration == Duration.zero || d.blackout) {
      fade.value = 1;
    } else {
      fade.forward(
        from: (d.previewClock.elapsedMilliseconds / d.previewDuration).clamp(
          0.0,
          1.0,
        ),
      );
    }
  }

  @override
  void dispose() {
    fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.desk;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ColoredBox(
        color: const Color(0xff191921),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 15, 0),
              child: Row(
                children: [
                  const Icon(
                    Icons.view_in_ar_outlined,
                    size: 17,
                    color: Colors.white70,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Stage monitor',
                      style: display.copyWith(
                        color: Colors.white,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.visibility_outlined,
                    size: 14,
                    color: Colors.white60,
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'Audience view',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            AspectRatio(
              aspectRatio: 3.03,
              child: AnimatedBuilder(
                animation: fade,
                builder: (c, _) {
                  final lamps = [
                    for (var i = 0; i < d.patch.length; i++)
                      Lamp.mix(d.previewFrom[i], d.lamps[i], fade.value),
                  ];
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTapUp: (tap) {
                      final w = c.size!.width;
                      d.select(
                        Group.single,
                        (tap.localPosition.dx * d.patch.length / w)
                            .floor()
                            .clamp(0, d.patch.length - 1),
                      );
                    },
                    child: RepaintBoundary(
                      key: const ValueKey('live-beams'),
                      child: CustomPaint(
                        painter: StagePainter([
                          for (final lamp in lamps)
                            Lamp(
                              lamp.rgb,
                              (lamp.level * d.grandMaster / 100).round(),
                            ),
                        ], d.blackout),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              child: Row(
                children: [
                  for (var i = 0; i < d.patch.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: d.indices.contains(i),
                        button: true,
                        label: 'Select ${d.patch[i].name}',
                        child: InkWell(
                          onTap: () => d.select(Group.single, i),
                          child: AnimatedContainer(
                            duration: motion(context, 150),
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              color: d.indices.contains(i)
                                  ? const Color(0xff30303a)
                                  : Colors.transparent,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Column(
                              children: [
                                Text(
                                  number(i + 1),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: d.blackout
                                        ? Colors.white60
                                        : Color.lerp(
                                            d.lamps[i].color,
                                            Colors.white,
                                            .45,
                                          ),
                                  ),
                                ),
                                Text(
                                  d.patch[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StagePainter extends CustomPainter {
  final List<Lamp> lamps;
  final bool dark;
  StagePainter(this.lamps, this.dark);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, p = Paint();
    void stroke(Offset a, Offset b, Color color, double width) {
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width,
      );
    }

    canvas.clipRect(Offset.zero & size);
    final floor = h * .77;
    // Velvet folds and a perspective floor retain the orientation during blackout.
    for (var i = 0; i < 58; i++) {
      final x = w * i / 58;
      p.shader = ui.Gradient.linear(
        Offset(x, 0),
        Offset(x + w / 58, 0),
        [
          const Color(0xff191921),
          const Color(0xff23212b),
          const Color(0xff191921),
        ],
        [0, .55, 1],
      );
      canvas.drawRect(Rect.fromLTWH(x, h * .17, w / 58, h * .62), p);
    }
    p.shader = ui.Gradient.linear(Offset(0, floor), Offset(0, h), [
      const Color(0xff35303b),
      const Color(0xff1b1b23),
    ]);
    canvas.drawRect(Rect.fromLTWH(0, floor, w, h - floor), p);
    p.shader = null;
    for (int i = -8; i <= 16; i++) {
      stroke(
        Offset(w * .5 + (i - 4) * w * .066, floor),
        Offset(w * .5 + (i - 4) * w * .14, h),
        Colors.white.withValues(alpha: .09),
        .7,
      );
    }
    for (final y in [.78, .81, .86, .94]) {
      stroke(
        Offset(0, h * y),
        Offset(w, h * y),
        Colors.white.withValues(alpha: .075),
        .7,
      );
    }
    final rail = h * .12;
    for (var i = 0; i < 26; i++) {
      final x = i * w / 26;
      stroke(
        Offset(x, rail - 3),
        Offset(x + w / 52, rail + 3),
        const Color(0xff54515e),
        .85,
      );
      stroke(
        Offset(x + w / 52, rail + 3),
        Offset(x + w / 26, rail - 3),
        const Color(0xff54515e),
        .85,
      );
    }
    for (final off in [-3.5, 3.5]) {
      stroke(
        Offset(0, rail + off),
        Offset(w, rail + off),
        const Color(0xff6a6473),
        1.35,
      );
    }
    for (int i = 0; i < lamps.length; i++) {
      final x = w * (i + .5) / lamps.length,
          end = x + (w / 2 - x) * .12,
          y = rail + h * .14,
          bottom = h * (i == 0 || i == lamps.length - 1 ? 0.88 : 0.83);
      final c = lamps[i].color, power = dark ? 0.0 : lamps[i].level / 100;
      if (power > 0) {
        canvas.save();
        canvas.translate(end, bottom);
        canvas.scale(w * .16, h * .105);
        p.shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [
            c.withValues(alpha: .71 * power),
            c.withValues(alpha: .25 * power),
            c.withValues(alpha: 0),
          ],
          [0, .36, 1],
        );
        canvas.drawCircle(Offset.zero, 1, p);
        p.shader = null;
        canvas.restore();
        for (int layer = 0; layer < 20; layer++) {
          final radius = w * (.043 + .0046 * layer);
          final path = Path()
            ..moveTo(x - 4, y)
            ..lineTo(x + 4, y)
            ..lineTo(end + radius, bottom)
            ..quadraticBezierTo(end, bottom + h * .09, end - radius, bottom)
            ..close();
          p.shader = ui.Gradient.linear(
            Offset(x, y),
            Offset(end, bottom + h * .04),
            [
              c.withValues(alpha: .115 * power),
              c.withValues(alpha: .062 * power),
              c.withValues(alpha: .016 * power),
            ],
            [0, .64, 1],
          );
          canvas.drawPath(path, p);
        }
        p.shader = null;
      }
      stroke(Offset(x, rail + 3), Offset(x, y - 5), const Color(0xff97909d), 2);
      canvas.save();
      canvas.translate(x, y - 4);
      canvas.rotate((x - end) / w * 3);
      p.color = const Color(0xff0d0e13);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-8, -6, 16, 10),
          const Radius.circular(3),
        ),
        p,
      );
      for (var row = 0; row < 2; row++) {
        stroke(
          Offset(-6, -4.0 + 3 * row),
          Offset(6, -4.0 + 3 * row),
          const Color(0xff57555e),
          .8,
        );
      }
      p.color = power == 0
          ? const Color(0xff55515a)
          : Color.lerp(
              const Color(0xff535058),
              Color.lerp(c, Colors.white, .68),
              math.sqrt(power),
            )!;
      canvas.drawOval(const Rect.fromLTWH(-7, 2, 14, 4), p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(StagePainter old) => true;
}
