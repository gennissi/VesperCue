import 'package:flutter/material.dart';

import 'models.dart';
import 'style.dart';

const colourSwatches = [
  ('Red', 0xff483f),
  ('Orange', 0xff7739),
  ('Amber', 0xffba68),
  ('Gold', 0xffdc5c),
  ('Green', 0x42db78),
  ('Cyan', 0x27d7de),
  ('Blue', 0x4e86ff),
  ('Lavender', 0xbe7bff),
  ('Pink', 0xf77bad),
  ('White', 0xffffff),
];

String colourLabel(int rgb) =>
    colourSwatches.where((s) => s.$2 == rgb).firstOrNull?.$1 ??
    switch (rgb) {
      0x687dff => 'Periwinkle',
      0xff9350 => 'Apricot',
      0xffcd79 => 'Pale gold',
      0xdaabff => 'Lilac',
      _ => '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}',
    };

/// Fixture order is the same as the stage. Each segment shows its output at
/// the saved brightness, and the tooltip describes the underlying colour.
class SceneColours extends StatelessWidget {
  const SceneColours(this.lamps, this.fixtures, {super.key, this.height = 18});

  final List<Lamp> lamps;
  final List<Fixture> fixtures;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      children: [
        for (final (i, lamp) in lamps.indexed)
          Expanded(
            child: Tooltip(
              message:
                  '${fixtures[i].name} · ${colourLabel(lamp.rgb)} · ${lamp.level}%',
              child: Container(
                margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
                decoration: BoxDecoration(
                  color: Color.lerp(Colors.black, lamp.color, lamp.level / 100),
                  border: Border.all(color: line),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
