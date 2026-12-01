import 'package:flutter/material.dart';

const orange = Color(0xfffc562c),
    ink = Color(0xfff1f0ed),
    onAccent = Color(0xff17120f),
    selectedPanel = Color(0xff4d2a22),
    paper = Color(0xff111216),
    panel = Color(0xff1c1e24),
    line = Color(0xff373a42),
    muted = Color(0xffb2b4bd),
    green = Color(0xffadd5ae);
const display = TextStyle(
  fontFamily: 'Barlow',
  fontWeight: FontWeight.w600,
  color: ink,
);
TextStyle heading(double size) =>
    display.copyWith(fontSize: size, height: 1.06, letterSpacing: -size * .033);
const small = TextStyle(
  fontSize: 12,
  color: muted,
  fontWeight: FontWeight.w500,
);
String number(int n) => n.toString().padLeft(2, '0');
Duration motion(BuildContext c, int ms) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : ms);

class BrandMark extends StatelessWidget {
  const BrandMark({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      color: orange,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Center(
      child: Transform.rotate(
        angle: -.25,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final h in [10.0, 19.0, 14.0])
              Container(
                width: 3,
                height: h,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: onAccent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? action;
  const SectionTitle(this.title, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Row(
      children: [
        Expanded(child: Text(title, style: heading(23))),
        ?action,
      ],
    ),
  );
}

class Box extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const Box({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  @override
  Widget build(BuildContext c) => Material(
    color: panel,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: line),
    ),
    child: SizedBox(
      width: double.infinity,
      child: Padding(padding: padding, child: child),
    ),
  );
}

Future<String?> nameDialog(
  BuildContext context,
  String title, {
  String initial = '',
  String label = 'Name',
}) async {
  String value = initial;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, rebuild) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          maxLength: 60,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
          onChanged: (s) => rebuild(() => value = s.trim()),
          onFieldSubmitted: (s) {
            if (s.trim().isNotEmpty) Navigator.pop(ctx, s.trim());
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: value.trim().isEmpty
                ? null
                : () => Navigator.pop(ctx, value.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
