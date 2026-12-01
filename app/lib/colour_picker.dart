import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'style.dart';
import 'models.dart';
import 'scene_colours.dart';

Future<int?> pickColor(
  BuildContext context,
  List<Lamp> lamps,
  List<Fixture> fixtures,
  List<int> indices,
  String target, {
  ValueChanged<int>? onPreview,
}) {
  final picker = _ColourPicker(
    lamps: lamps,
    fixtures: fixtures,
    indices: indices,
    target: target,
    onPreview: onPreview,
  );
  if (MediaQuery.sizeOf(context).width >= 600) {
    return showDialog<int>(
      context: context,
      builder: (_) => Dialog(
        constraints: const BoxConstraints(maxWidth: 460),
        child: picker,
      ),
    );
  }
  return showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(top: false, child: picker),
  );
}

class _ColourPicker extends StatefulWidget {
  final List<Lamp> lamps;
  final List<Fixture> fixtures;
  final List<int> indices;
  final String target;
  final ValueChanged<int>? onPreview;
  const _ColourPicker({
    required this.lamps,
    required this.fixtures,
    required this.indices,
    required this.target,
    this.onPreview,
  });

  @override
  State<_ColourPicker> createState() => _ColourPickerState();
}

class _ColourPickerState extends State<_ColourPicker> {
  late HSVColor hsv = HSVColor.fromColor(
    widget.lamps[widget.indices.first].color,
  );

  void choose(HSVColor value) {
    setState(() => hsv = value);
    widget.onPreview?.call(value.toColor().toARGB32() & 0xffffff);
  }

  @override
  Widget build(BuildContext context) {
    final color = hsv.toColor();
    final rgb = color.toARGB32() & 0xffffff;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Custom colour', style: heading(27)),
                    const SizedBox(height: 4),
                    Text(widget.target, style: small),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Cancel',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SceneColours(
            [
              for (final (i, lamp) in widget.lamps.indexed)
                widget.indices.contains(i) ? Lamp(rgb, lamp.level) : lamp,
            ],
            widget.fixtures,
            height: 28,
          ),
          const SizedBox(height: 18),
          Text(
            widget.onPreview == null
                ? 'Tap or drag to choose a colour'
                : 'Tap or drag to preview on the selected lights.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          _Spectrum(value: hsv, onChanged: choose),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Shade'),
              Expanded(
                child: Slider(
                  value: hsv.value,
                  divisions: 100,
                  semanticFormatterCallback: (v) =>
                      '${(v * 100).round()} percent',
                  onChanged: (v) => choose(hsv.withValue(v)),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '${(hsv.value * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: small,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (c, box) {
              final cols = MediaQuery.textScalerOf(c).scale(12) > 18 ? 3 : 5;
              return Wrap(
                runSpacing: 6,
                children: [
                  for (final (label, shade) in colourSwatches)
                    SizedBox(
                      width: box.maxWidth / cols,
                      child: Semantics(
                        button: true,
                        selected: rgb == shade,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => choose(
                            HSVColor.fromColor(Color(0xff000000 | shade)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0xff000000 | shade),
                                  ),
                                  child: rgb == shade
                                      ? const Icon(
                                          Icons.check,
                                          size: 19,
                                          color: Colors.black,
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: small,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const Divider(height: 26),
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: muted),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  colourLabel(rgb),
                  style: display.copyWith(fontSize: 16),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, rgb),
                child: const Text('Apply colour'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Hue runs along the horizontal axis. The vertical white blend follows HSV saturation.
class _Spectrum extends StatelessWidget {
  final HSVColor value;
  final ValueChanged<HSVColor> onChanged;
  const _Spectrum({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const height = 146.0;
      final width = box.maxWidth;
      void choose(Offset p) => onChanged(
        value
            .withHue((p.dx / width).clamp(0.0, 1.0) * 360)
            .withSaturation((p.dy / height).clamp(0.0, 1.0)),
      );
      void step(double hue, double sat) => onChanged(
        value
            .withHue((value.hue + hue) % 360)
            .withSaturation((value.saturation + sat).clamp(0.0, 1.0)),
      );
      final ringX = (value.hue / 360 * width).clamp(11.0, width - 11);
      final ringY = (value.saturation * height).clamp(11.0, height - 11);
      String describe(double hue) =>
          'Hue ${hue.round()} degrees, saturation ${(value.saturation * 100).round()} percent';
      return Semantics(
        label: 'Colour spectrum',
        value: describe(value.hue),
        increasedValue: describe((value.hue + 10) % 360),
        decreasedValue: describe((value.hue - 10) % 360),
        onIncrease: () => step(10, 0),
        onDecrease: () => step(-10, 0),
        child: Focus(
          onKeyEvent: (node, event) {
            if (event is KeyUpEvent) return KeyEventResult.ignored;
            final key = event.logicalKey;
            if (key == LogicalKeyboardKey.arrowLeft) {
              step(-5, 0);
            } else if (key == LogicalKeyboardKey.arrowRight) {
              step(5, 0);
            } else if (key == LogicalKeyboardKey.arrowUp) {
              step(0, -.05);
            } else if (key == LogicalKeyboardKey.arrowDown) {
              step(0, .05);
            } else {
              return KeyEventResult.ignored;
            }
            return KeyEventResult.handled;
          },
          child: GestureDetector(
            key: const ValueKey('colour-spectrum'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (p) => choose(p.localPosition),
            onPanStart: (p) => choose(p.localPosition),
            onPanUpdate: (p) => choose(p.localPosition),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: height,
                width: width,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xffff0000),
                            Color(0xffffff00),
                            Color(0xff00ff00),
                            Color(0xff00ffff),
                            Color(0xff0000ff),
                            Color(0xffff00ff),
                            Color(0xffff0000),
                          ],
                        ),
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.white, Color(0x00ffffff)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: ringX - 10,
                      top: ringY - 10,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: value.withValue(1).toColor(),
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black87,
                              spreadRadius: 1,
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
