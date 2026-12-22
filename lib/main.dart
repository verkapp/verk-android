import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dates.dart';
import 'screens/history.dart';
import 'screens/settings.dart';
import 'screens/task_list.dart';
import 'store.dart';
import 'sync.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = TodoStore(prefs);
  final sync = SyncService(store);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(value: sync),
      ],
      child: const TodoApp(),
    ),
  );
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final (accent, mode, light, dark) = context
        .select<TodoStore, (String, String, String, String)>(
          (s) => (
            s.settings.accent,
            s.settings.themeMode,
            s.settings.lightTheme,
            s.settings.darkTheme,
          ),
        );
    return MaterialApp(
      title: 'Verk',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(themeOrDefault(light, dark: false), accent),
      darkTheme: buildTheme(themeOrDefault(dark, dark: true), accent),
      themeMode: switch (mode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      // Barres système assorties au fond du thème affiché.
      builder: (context, child) {
        final c = context.colors;
        final icons = c.theme.dark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icons,
            systemNavigationBarColor: c.chrome,
            systemNavigationBarIconBrightness: icons,
          ),
          child: child!,
        );
      },
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  static const _autoDeferTick = Duration(seconds: 30);

  int _index = 0;
  Timer? _autoDeferTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Récupération au démarrage, comme sur le desktop.
    WidgetsBinding.instance.addPostFrameCallback((_) => _catchUp());
    _autoDeferTimer = Timer.periodic(_autoDeferTick, (_) => _autoDefer());
  }

  @override
  void dispose() {
    _autoDeferTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final sync = context.read<SyncService>();
    if (state == AppLifecycleState.resumed) _catchUp();
    // Évite de perdre un envoi différé si Android met l'app en veille juste après une modification.
    if (state == AppLifecycleState.paused) sync.flush();
  }

  /// Synchronise d'abord, puis rattrape le report automatique : reporter des
  /// tâches pas encore à jour (terminées ailleurs, par exemple) les rouvrirait
  /// à la fusion, puisque le report les rend plus récentes.
  Future<void> _catchUp() async {
    await context.read<SyncService>().syncIfStale();
    if (mounted) _autoDefer();
  }

  void _autoDefer() {
    // Pendant une synchro, on réessaie au prochain tick.
    if (context.read<SyncService>().syncing) return;
    final now = DateTime.now();
    final r = context.read<TodoStore>().runAutoDefer(now);
    if (r.count == 0 || !mounted) return;
    final n = r.count;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '$n tâche${n > 1 ? 's non terminées reportées' : ' non terminée reportée'} à ${deferDayLabel(r.day!, now)}.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  static const _pages = <Widget>[
    TaskListScreen(todayMode: true),
    TaskListScreen(todayMode: false),
    HistoryScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny_rounded),
            label: "Aujourd'hui",
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Tâches',
          ),
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline_rounded),
            selectedIcon: Icon(Icons.check_circle_rounded),
            label: 'Terminées',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Réglages',
          ),
        ],
      ),
    );
  }
}
