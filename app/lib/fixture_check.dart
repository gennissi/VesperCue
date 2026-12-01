import 'package:flutter/material.dart';

import 'desk.dart';
import 'models.dart';
import 'style.dart';

class FixtureCheck extends StatefulWidget {
  final Desk d;
  const FixtureCheck(this.d, {super.key});
  @override
  State<FixtureCheck> createState() => _FixtureCheckState();
}

class _FixtureCheckState extends State<FixtureCheck> {
  late final results = List<String?>.filled(widget.d.patch.length, null);
  int index = 0;
  String? testId, testBoot;
  bool sending = false;
  bool get ownsLook =>
      testId != null &&
      widget.d.last == testId &&
      widget.d.boot == testBoot &&
      !widget.d.blackout;
  Future<void> light() async {
    final d = widget.d;
    if (sending || !d.canSend) return;
    setState(() => sending = true);
    final last = d.last;
    await d.output(
      [
        for (var i = 0; i < results.length; i++)
          Lamp(0xffffff, i == index ? 10 : 0),
      ],
      '',
      '',
      time: 0,
    );
    if (!mounted) return;
    setState(() {
      sending = false;
      if (d.error == null && d.last != last && !d.blackout) {
        testId = d.last;
        testBoot = d.boot;
      }
    });
  }

  Future<void> mark(String result) async {
    if (sending || !ownsLook) return;
    final d = widget.d;
    setState(() => sending = true);
    await d.dark(true);
    if (!mounted) return;
    setState(() {
      sending = false;
      if (d.error == null && d.blackout) {
        results[index] = result;
        index++;
        testId = null;
      }
    });
  }

  Future<void> close() async {
    if (sending) return;
    final d = widget.d;
    if (ownsLook && d.online) {
      setState(() => sending = true);
      await d.dark(true);
      if (!mounted) return;
      setState(() => sending = false);
      if (!d.blackout && d.online) return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Guided fixture check'),
          leading: IconButton(onPressed: close, icon: const Icon(Icons.close)),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: d,
            builder: (_, _) => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(d.sim ? 'Simulation' : 'Live controller', style: small),
                if (index < results.length) ...[
                  Text(
                    'Fixture ${index + 1} of ${results.length}',
                    style: small,
                  ),
                  Text(d.patch[index].name, style: heading(30)),
                  Text(
                    'DMX ${d.patch[index].start}–${d.patch[index].start + d.patch[index].count - 1} · Grand master ${d.grandMaster}%',
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: d.canSend && !sending ? light : null,
                    child: const Text('Identify at 10% white'),
                  ),
                  Text(
                    'Check which light turns on. Recording the result sends blackout.',
                    style: small,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: ownsLook && d.canBlackout && !sending
                            ? () => mark('Seen')
                            : null,
                        child: const Text('Seen'),
                      ),
                      OutlinedButton(
                        onPressed: ownsLook && d.canBlackout && !sending
                            ? () => mark('Needs attention')
                            : null,
                        child: const Text('Needs attention'),
                      ),
                    ],
                  ),
                ] else
                  Text('Fixture check complete', style: heading(26)),
                if (d.error != null) Text(d.error!),
                if (!d.online)
                  TextButton(onPressed: d.sync, child: const Text('Reconnect')),
                for (final (i, status) in results.indexed)
                  if (status != null)
                    ListTile(
                      title: Text(d.patch[i].name),
                      subtitle: Text('DMX ${d.patch[i].start}'),
                      trailing: Text(status),
                    ),
                if (index == results.length)
                  FilledButton(onPressed: close, child: const Text('Done')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
