import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'desk.dart';
import 'show_file.dart';
import 'style.dart';

class ShowTools extends StatelessWidget {
  final Desk d;
  const ShowTools(this.d, {super.key});

  Future<void> file(BuildContext context, bool exporting) async {
    void report(String message) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }

    try {
      if (exporting) {
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Export VesperCue show',
          fileName: 'VesperCue-show.json',
          bytes: Uint8List.fromList(utf8.encode(d.exportShow())),
        );
        if (path != null) report('Show exported.');
        return;
      }
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (result == null || !context.mounted) return;
      final bytes = result.files.single.bytes;
      if (bytes == null || bytes.length > 8000000) {
        throw const FormatException('Choose a show file under 8 MB.');
      }
      final show = ShowFile.parse(utf8.decode(bytes));
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace this show?'),
          content: Text(
            'Import ${show.patch.length} fixtures, ${(show.data['scenes'] as List).length} scenes and ${(show.data['songs'] as List).length} songs. Export your current show first to keep a copy.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import show'),
            ),
          ],
        ),
      );
      if (ok == true) {
        await d.importShow(show);
        report('Show imported into Simulation.');
      }
    } catch (e) {
      report(
        e is FormatException
            ? e.message
            : 'Could not ${exporting ? 'export' : 'import'} the show. Check the file and try again.',
      );
    }
  }

  Future<void> editGroup(BuildContext context, [String? old]) async {
    var name = old ?? '';
    final members = {...?d.groups[old]};
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          final valid =
              name.trim().isNotEmpty &&
              members.isNotEmpty &&
              (name.trim() == old || !d.groups.containsKey(name.trim()));
          return AlertDialog(
            title: Text(
              old == null ? 'New fixture group' : 'Edit fixture group',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: name,
                    decoration: const InputDecoration(labelText: 'Group name'),
                    onChanged: (v) => refresh(() => name = v),
                  ),
                  for (final (i, f) in d.patch.indexed)
                    CheckboxListTile(
                      title: Text(f.name),
                      value: members.contains(i),
                      onChanged: (v) => refresh(() {
                        if (v == true) {
                          members.add(i);
                        } else {
                          members.remove(i);
                        }
                      }),
                    ),
                ],
              ),
            ),
            actions: [
              if (old != null)
                TextButton(
                  onPressed: () {
                    d.groups.remove(old);
                    if (d.namedGroup == old) d.namedGroup = null;
                    d.changed();
                    Navigator.pop(ctx);
                  },
                  child: const Text('Delete group'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: valid
                    ? () {
                        if (old != null) d.groups.remove(old);
                        d.groups[name.trim()] = members.toList()..sort();
                        if (old != null && d.namedGroup == old) {
                          d.namedGroup = name.trim();
                        }
                        d.changed();
                        Navigator.pop(ctx);
                      }
                    : null,
                child: const Text('Save group'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionTitle('Fixture groups'),
      Wrap(
        spacing: 8,
        children: [
          for (final name in d.groups.keys)
            ActionChip(
              label: Text(name),
              onPressed: () => editGroup(context, name),
            ),
          TextButton.icon(
            onPressed: () => editGroup(context),
            icon: const Icon(Icons.group_work_outlined),
            label: const Text('New group'),
          ),
        ],
      ),
      const SectionTitle('Show backup'),
      Wrap(
        spacing: 8,
        children: [
          OutlinedButton(
            onPressed: () => file(context, true),
            child: const Text('Export show'),
          ),
          OutlinedButton(
            onPressed: d.sim && !d.busy ? () => file(context, false) : null,
            child: const Text('Import show'),
          ),
        ],
      ),
      if (!d.sim)
        const Text('Switch to Simulation to import a show.', style: small),
    ],
  );
}
