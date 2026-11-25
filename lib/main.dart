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
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Tokens.sidebar,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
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
    final accent = accentById(
      context.select<TodoStore, String>((s) => s.settings.accent),
    );
    return MaterialApp(
      title: 'Todo',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(accent),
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
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Tokens.line)),
        ),
        child: NavigationBar(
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
              icon: Icon(Icons.history_rounded),
              selectedIcon: Icon(Icons.history_rounded),
              label: 'Historique',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Réglages',
            ),
          ],
        ),
      ),
    );
  }
}
