import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'desk.dart';
import 'style.dart';

Future<void> openSetlist(BuildContext context, Desk d) async {
  final order = List.of(d.setlist);
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('Service setlist'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, id) in order.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${i + 1}. ${d.songs.firstWhere((s) => s.id == id).name}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Move earlier',
                          onPressed: i == 0
                              ? null
                              : () => refresh(
                                  () => order.insert(i - 1, order.removeAt(i)),
                                ),
                          icon: const Icon(Icons.arrow_upward),
                        ),
                        IconButton(
                          tooltip: 'Move later',
                          onPressed: i + 1 == order.length
                              ? null
                              : () => refresh(
                                  () => order.insert(i + 1, order.removeAt(i)),
                                ),
                          icon: const Icon(Icons.arrow_downward),
                        ),
                        IconButton(
                          tooltip: 'Remove from setlist',
                          onPressed: () => refresh(() => order.removeAt(i)),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ],
                    ),
                  ),
                for (final s in d.songs.where((s) => !order.contains(s.id)))
                  ListTile(
                    title: Text(s.name),
                    trailing: const Icon(Icons.add),
                    onTap: () => refresh(() => order.add(s.id)),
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
            onPressed: () {
              d.setlist = order;
              d.changed();
              Navigator.pop(ctx);
            },
            child: const Text('Save setlist'),
          ),
        ],
      ),
    ),
  );
}

class Performance extends StatefulWidget {
  final Desk d;
  const Performance(this.d, {super.key});
  @override
  State<Performance> createState() => _PerformanceState();
}

class _PerformanceState extends State<Performance> with WidgetsBindingObserver {
  bool awakeFailed = false, exiting = false;
  Future<void> keepAwake() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {
      if (mounted) setState(() => awakeFailed = true);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(keepAwake());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(keepAwake());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(WakelockPlus.disable().catchError((Object _) {}));
    super.dispose();
  }

  Future<void> leave() async {
    if (exiting) return;
    exiting = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exit Performance mode?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    exiting = false;
    if (ok == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Performance mode'),
          actions: [
            IconButton(
              tooltip: 'Exit performance mode',
              onPressed: leave,
              icon: const Icon(Icons.lock_open),
            ),
          ],
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: d,
            builder: (_, _) {
              final following = d.nextServiceSong;
              final end = d.index >= 0 && d.next == null;
              final needsStart =
                  !d.setlist.contains(d.selected) && d.setlist.isNotEmpty;
              final start = needsStart
                  ? d.songs.firstWhere((s) => s.id == d.setlist.first)
                  : end
                  ? following
                  : null;
              final ready = d.canSend && (!d.blackout || !d.hasLook);
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 650),
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        d.sim
                            ? 'Simulation'
                            : d.online
                            ? 'Connected'
                            : 'Offline',
                        style: small,
                      ),
                      Text(d.song.name, style: heading(34)),
                      Text(
                        d.index >= 0
                            ? d.song.cues[d.index].name
                            : 'No active cue',
                        style: heading(26),
                      ),
                      if (d.error != null) Text(d.error!),
                      if (!d.online)
                        TextButton(
                          onPressed: d.sync,
                          child: const Text('Reconnect'),
                        ),
                      if (awakeFailed)
                        const Text(
                          'Keep the screen awake using device settings.',
                        ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(66),
                        ),
                        icon: const Icon(Icons.skip_next),
                        onPressed: !ready
                            ? null
                            : start != null
                            ? (start.cues.isEmpty
                                  ? null
                                  : () => d.startServiceSong(start))
                            : end || d.song.cues.isEmpty
                            ? null
                            : d.advanceOrRestart,
                        label: Text(
                          start != null
                              ? 'Start ${needsStart ? 'setlist' : 'next song'} · ${start.name}'
                              : end
                              ? 'End of service'
                              : 'Next cue · ${d.next?.name ?? 'Add a cue'}',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: ready && d.index > 0 ? d.previousCue : null,
                        icon: const Icon(Icons.skip_previous),
                        label: const Text('Previous cue'),
                      ),
                      const Divider(),
                      FilledButton.tonal(
                        onPressed: d.canBlackout ? () => d.dark(true) : null,
                        child: const Text('Blackout'),
                      ),
                      OutlinedButton(
                        onPressed: d.canSend && d.blackout && d.hasLook
                            ? () => d.dark(false)
                            : null,
                        child: const Text('Restore lights'),
                      ),
                      if (d.commandStatus != null)
                        Text(d.commandStatus!, style: small),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
