import 'package:flutter/material.dart';

import 'models.dart';
import 'show_tools.dart';
import 'desk.dart';
import 'fixture_check.dart';
import 'style.dart';

class SetupScreen extends StatelessWidget {
  final Desk d;
  const SetupScreen(this.d, {super.key});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
    children: [
      Text('Setup', style: heading(36)),
      SectionTitle('Controller'),
      Box(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Simulation mode', style: heading(20)),
              subtitle: Text(
                d.sim
                    ? 'Rehearse on this device.'
                    : 'Using the local Wi-Fi controller.',
                style: small,
              ),
              value: d.sim,
              onChanged: d.busy ? null : (value) => d.mode(value),
            ),
            if (!d.sim && d.patch.any((f) => !f.readyForOutput))
              const Text(
                'Open each unverified fixture below to review its channels.',
                style: small,
              ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.router_outlined),
              title: const Text('Controller address'),
              subtitle: Text(d.address),
              trailing: const Icon(Icons.edit_outlined, size: 18),
              onTap: d.busy
                  ? null
                  : () async {
                      final value = await nameDialog(
                        context,
                        'Controller address',
                        initial: d.address,
                        label: 'Local IPv4 address',
                      );
                      if (value == null) return;
                      final parts = value.split('.');
                      if (parts.length != 4 ||
                          parts.any(
                            (x) =>
                                !RegExp(r'^[0-9]{1,3}$').hasMatch(x) ||
                                (int.tryParse(x) ?? 256) > 255,
                          )) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Enter a valid IPv4 address.'),
                            ),
                          );
                        }
                        return;
                      }
                      await d.mode(d.sim, host: value);
                    },
            ),
            if (!d.sim)
              TextButton.icon(
                onPressed: d.busy ? null : d.sync,
                icon: const Icon(Icons.sync),
                label: Text(d.online ? 'Refresh status' : 'Reconnect'),
              ),
          ],
        ),
      ),
      const SectionTitle('Fixture patch'),
      const Text(
        'Audience order, from left to right. Verify each channel against the fixture chart before live use.',
        style: small,
      ),
      const SizedBox(height: 10),
      for (final (i, f) in d.patch.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Box(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: Text(number(i + 1), style: heading(23)),
              title: Text(f.name),
              subtitle: Text(
                'DMX ${f.start}–${f.start + f.count - 1} · ${f.isLp007Rgb
                    ? 'LP007 RGB'
                    : f.confirmed
                    ? 'Verified profile'
                    : 'Unverified profile'}',
                style: small,
              ),
              trailing: const Icon(Icons.tune),
              onTap: () async {
                final updated = await showModalBottomSheet<Fixture>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => PatchEditor(d, i),
                );
                if (updated != null) {
                  d.patch[i] = updated;
                  d.changed();
                }
              },
            ),
          ),
        ),
      if (!d.sim)
        const Text(
          'Switch to Simulation to add or remove lights.',
          style: small,
        )
      else
        Wrap(
          children: [
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add fixture'),
              onPressed:
                  d.busy ||
                      d.patch.length >= maxFixtures ||
                      d.freeRgbAddress == null
                  ? null
                  : () => d.resizePatch(add: true),
            ),
            if (d.patch.length > 1)
              TextButton(
                onPressed: d.busy
                    ? null
                    : () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('Remove ${d.patch.last.name}?'),
                            content: const Text(
                              'This removes the last fixture and its colour from every saved scene.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) d.resizePatch(add: false);
                      },
                child: const Text('Remove last fixture'),
              ),
          ],
        ),
      ShowTools(d),
      const SectionTitle('Fixture test'),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.checklist),
          label: const Text('Guided fixture check'),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => FixtureCheck(d)),
          ),
        ),
      ),
      const Text(
        'Select a PAR to send 10% white to it and dim the other fixtures. Recall a scene to finish.',
        style: small,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final (i, f) in d.patch.indexed)
            OutlinedButton.icon(
              onPressed: d.canSend
                  ? () => d.output(
                      [
                        for (int j = 0; j < d.patch.length; j++)
                          Lamp(0xffffff, i == j ? 10 : 0),
                      ],
                      '',
                      '',
                      time: 0,
                    )
                  : null,
              icon: const Icon(Icons.lightbulb_outline, size: 16),
              label: Text(f.name),
            ),
        ],
      ),
    ],
  );
}

class PatchEditor extends StatefulWidget {
  final Desk d;
  final int index;
  const PatchEditor(this.d, this.index, {super.key});
  @override
  State<PatchEditor> createState() => _PatchEditorState();
}

class _PatchEditorState extends State<PatchEditor> {
  late final f = widget.d.patch[widget.index];
  late final Map<String, String> fields = {
    'Fixture name': f.name,
    'Start address': '${f.start}',
    'Channels': '${f.count}',
    'Red': '${f.red}',
    'Green': '${f.green}',
    'Blue': '${f.blue}',
    'Master dimmer': '${f.master}',
    'Fixed channels': f.fixed.entries
        .map((e) => '${e.key}=${e.value}')
        .join(', '),
  };
  late bool checked = f.confirmed;
  String? error;
  void submit() {
    try {
      int n(String key) => int.parse(fields[key]!.trim());
      final fixed = <int, int>{};
      for (final part
          in fields['Fixed channels']!
              .split(',')
              .where((v) => v.trim().isNotEmpty)) {
        final kv = part.split('=');
        if (kv.length != 2) throw const FormatException();
        final k = int.parse(kv[0].trim());
        if (fixed.containsKey(k)) throw const FormatException();
        fixed[k] = int.parse(kv[1].trim());
      }
      final candidate = Fixture(
        fields['Fixture name']!.trim(),
        n('Start address'),
        count: n('Channels'),
        red: n('Red'),
        green: n('Green'),
        blue: n('Blue'),
        master: n('Master dimmer'),
        fixed: fixed,
        confirmed: checked,
      );
      final patch = List.of(widget.d.patch)..[widget.index] = candidate;
      final issue = patchError(patch);
      if (issue != null) {
        setState(() => error = issue);
        return;
      }
      Navigator.pop(context, candidate);
    } on FormatException {
      setState(
        () => error =
            'Enter whole numbers. Use channel=value for each fixed channel.',
      );
    }
  }

  @override
  Widget build(BuildContext c) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Configure PAR ${number(widget.index + 1)}', style: heading(26)),
          const SizedBox(height: 8),
          const Text(
            'Profile channels are relative to the start address. Use 0 for an unused master dimmer.',
            style: small,
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (ctx, b) => Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final (i, e) in fields.entries.indexed)
                  SizedBox(
                    width: i == 0 || i == 7
                        ? b.maxWidth
                        : (b.maxWidth - 10) / 2,
                    child: TextFormField(
                      initialValue: e.value,
                      keyboardType: i == 0 || i == 7
                          ? TextInputType.text
                          : TextInputType.number,
                      decoration: InputDecoration(
                        labelText: e.key,
                        helperText: i == 7
                            ? 'Optional, e.g. channel=value'
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        fields[e.key] = v;
                        if (checked) setState(() => checked = false);
                      },
                    ),
                  ),
              ],
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Verified against the fixture chart'),
            value: checked,
            onChanged: (v) => setState(() => checked = v!),
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(c).colorScheme.error),
            ),
          FilledButton(onPressed: submit, child: const Text('Save fixture')),
        ],
      ),
    ),
  );
}
