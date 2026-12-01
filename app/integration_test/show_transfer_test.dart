import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stage_desk/desk.dart';
import 'package:stage_desk/show_file.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('import portable backup and reopen the transferred show', (
    t,
  ) async {
    SharedPreferences.setPrefix('transfer_test.');
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    final desk = Desk(prefs);
    await desk.init();
    const input = String.fromEnvironment('SHOW_FILE_BASE64');
    final file = ShowFile.parse(
      input.isEmpty ? desk.exportShow() : utf8.decode(base64Decode(input)),
    );
    await desk.importShow(file);
    final reopened = Desk(prefs);
    await reopened.init();
    final actual = jsonDecode(reopened.exportShow());
    for (final e in file.data.entries) {
      expect(actual[e.key], e.value);
    }
    expect(reopened.sim, isTrue);
    expect(reopened.blackout, isTrue);
  });
}
