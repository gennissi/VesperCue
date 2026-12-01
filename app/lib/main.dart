import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desk.dart';
import 'style.dart';
import 'live.dart';
import 'library.dart';
import 'setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final desk = Desk(await SharedPreferences.getInstance());
  await desk.init();
  runApp(StageDesk(desk));
}

class StageDesk extends StatelessWidget {
  final Desk desk;
  const StageDesk(this.desk, {super.key});
  @override
  Widget build(BuildContext context) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: orange,
          brightness: Brightness.dark,
        ).copyWith(
          primary: orange,
          onPrimary: onAccent,
          surface: paper,
          onSurface: ink,
          secondaryContainer: selectedPanel,
          onSecondaryContainer: ink,
        );
    final theme = ThemeData(
      brightness: Brightness.dark,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: panel,
        modalBackgroundColor: panel,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: panel),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Color(0xff303239),
        contentTextStyle: TextStyle(color: ink),
        behavior: SnackBarBehavior.floating,
      ),
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: paper,
      dividerColor: line,
      dividerTheme: const DividerThemeData(color: line),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: ink),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: line),
        ),
      ),
      chipTheme: ChipThemeData(
        selectedColor: selectedPanel,
        backgroundColor: panel,
        side: const BorderSide(color: line),
        labelStyle: WidgetStateTextStyle.resolveWith(
          (s) => TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected) ? Colors.white : ink,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      sliderTheme: const SliderThemeData(
        trackHeight: 4,
        showValueIndicator: ShowValueIndicator.never,
      ),
    );
    return MaterialApp(
      title: 'VesperCue',
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: theme,
      themeMode: ThemeMode.dark,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          systemNavigationBarColor: paper,
          statusBarColor: Colors.transparent,
        ),
        child: child!,
      ),
      home: Console(desk),
    );
  }
}

class Console extends StatefulWidget {
  final Desk d;
  const Console(this.d, {super.key});
  @override
  State<Console> createState() => _ConsoleState();
}

class _ConsoleState extends State<Console> with WidgetsBindingObserver {
  int page = 0;
  Timer? poll;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    poll = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!widget.d.sim) widget.d.sync();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.d.sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.d,
    builder: (ctx, _) {
      final d = widget.d;
      final wide = MediaQuery.sizeOf(context).width >= 720;
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1440 : 700),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 7),
                    child: Row(
                      children: [
                        const BrandMark(),
                        const SizedBox(width: 9),
                        Expanded(child: Text('VesperCue', style: heading(23))),
                        if (wide) ...[
                          navigation(horizontal: true),
                          const Spacer(),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: d.sim ? const Color(0xff23352c) : panel,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                d.sim
                                    ? Icons.science_outlined
                                    : d.online
                                    ? Icons.wifi
                                    : Icons.wifi_off,
                                size: 14,
                                color: green,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                d.sim
                                    ? 'Simulation'
                                    : d.online
                                    ? 'Connected'
                                    : 'Offline',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: green,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (d.error != null)
                    Material(
                      color: selectedPanel,
                      child: ListTile(
                        dense: true,
                        title: Text(d.error!),
                        trailing: !d.online
                            ? TextButton(
                                onPressed: d.sync,
                                child: const Text('Reconnect'),
                              )
                            : null,
                      ),
                    ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: motion(context, 180),
                      child: switch (page) {
                        0 => LiveScreen(d),
                        1 => Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 850),
                            child: LibraryScreen(d),
                          ),
                        ),
                        _ => Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 850),
                            child: SetupScreen(d),
                          ),
                        ),
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: wide
            ? null
            : Material(
                color: panel,
                child: SafeArea(
                  top: false,
                  child: navigation(horizontal: false),
                ),
              ),
      );
    },
  );

  Widget navigation({required bool horizontal}) {
    const items = [
      ('Live', Icons.graphic_eq_rounded),
      ('Songs & scenes', Icons.library_music_outlined),
      ('Setup', Icons.tune_rounded),
    ];
    return Row(
      mainAxisSize: horizontal ? MainAxisSize.min : MainAxisSize.max,
      children: [
        for (final (i, (label, icon)) in items.indexed)
          if (horizontal)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: page == i ? selectedPanel : null,
                  foregroundColor: page == i ? ink : muted,
                ),
                onPressed: () => setState(() => page = i),
                icon: Icon(icon, size: 18, color: page == i ? orange : muted),
                label: Text(label),
              ),
            )
          else
            Expanded(
              child: Semantics(
                selected: page == i,
                button: true,
                child: InkWell(
                  onTap: () => setState(() => page = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: motion(context, 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: page == i
                                ? selectedPanel
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            icon,
                            size: 20,
                            color: page == i ? orange : muted,
                          ),
                        ),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: page == i
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: page == i ? ink : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
