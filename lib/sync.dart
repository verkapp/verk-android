import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'dates.dart';
import 'snapshot.dart';
import 'store.dart';
import 'sync_layout.dart';

/// Synchronisation git, compatible avec l'app desktop (Verk 3.0) : un fichier par
/// tâche dans un dépôt que l'on fetch, fusionne, commit puis push (voir sync_layout.dart). Le transport git passe par JGit (Kotlin).
class SyncService extends ChangeNotifier {
  static const _channel = MethodChannel('todo/git');
  static const _debounce = Duration(seconds: 8);
  static const _attempts = 3;

  final TodoStore store;
  bool syncing = false;
  Timer? _timer;
  DateTime? _lastRun;

  SyncService(this.store) {
    store.onLocalChange = requestSync;
  }

  Future<String> _dir() async =>
      '${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}sync';

  Map<String, Object?> _args(String dir, {String? message}) => {
    'dir': dir,
    'remote': store.sync.remote,
    'user': store.sync.user,
    'token': store.sync.token,
    'branch': store.sync.branch,
    'message': ?message,
  };

  /// Envoi différé : plusieurs modifications rapprochées donnent une seule synchro.
  void requestSync() {
    final c = store.sync;
    if (!c.configured || !c.enabled) return;
    _timer?.cancel();
    _timer = Timer(_debounce, () => run());
  }

  /// Envoie tout de suite une modification en attente.
  void flush() {
    if (_timer?.isActive ?? false) run();
  }

  /// Synchro au démarrage / retour au premier plan, au plus une fois par minute.
  Future<void> syncIfStale() async {
    final c = store.sync;
    if (!c.configured || !c.enabled || syncing) return;
    if (_lastRun != null &&
        DateTime.now().difference(_lastRun!) < const Duration(minutes: 1)) {
      return;
    }
    await run();
  }

  /// Teste l'accès au dépôt et détecte sa branche par défaut.
  Future<String> detectBranch(String remote, String user, String token) async {
    try {
      final branch = await _channel.invokeMethod<String>('detectBranch', {
        'remote': remote,
        'user': user,
        'token': token,
      });
      return branch ?? 'main';
    } on PlatformException catch (e) {
      throw e.message ?? 'dépôt inaccessible';
    }
  }

  Future<void> disconnect() async {
    _timer?.cancel();
    try {
      await _channel.invokeMethod('reset', {'dir': await _dir()});
    } catch (_) {}
    final c = store.sync;
    c
      ..remote = ''
      ..token = ''
      ..enabled = false
      ..lastAt = 0
      ..lastError = '';
    store.saveSync(c);
  }

  /// Un aller-retour complet. Renvoie vrai si la synchro a réussi.
  Future<bool> run() async {
    final cfg = store.sync;
    if (!cfg.configured || syncing) return false;
    _timer?.cancel();
    syncing = true;
    notifyListeners();
    try {
      await _perform();
      cfg
        ..lastAt = nowMs()
        ..lastError = '';
      return true;
    } on PlatformException catch (e) {
      cfg.lastError = e.message ?? 'erreur git';
      return false;
    } catch (e) {
      cfg.lastError = '$e';
      return false;
    } finally {
      _lastRun = DateTime.now();
      syncing = false;
      store.saveSync(cfg);
      notifyListeners();
    }
  }

  Future<void> _perform() async {
    final dir = await _dir();
    String? lastReject;

    for (var attempt = 0; attempt < _attempts; attempt++) {
      final remoteExists =
          await _channel.invokeMethod<bool>('prepare', _args(dir)) ?? false;

      // Un todo.json au format 2 (Todo, Verk 2.0) est migré par l'écriture
      // ci-dessous ; le commit le dit.
      var migrating = false;
      if (remoteExists) {
        final repo = readRepoSnapshot(dir, nowMs());
        migrating = repo.legacy;
        final remote = repo.snapshot;
        if (store.pristine && remote.profiles.isNotEmpty) {
          // Appareil vierge : on reprend le dépôt tel quel plutôt que de dupliquer les profils de départ.
          store.adoptRemote(remote);
        } else {
          final local = store.toSnapshot();
          final merged = mergeSnapshots(local, remote, nowMs());
          // Un chrono en cours reste propre à cet appareil.
          if (!merged.sameAs(local)) store.applyMerged(merged);
        }
      }

      await Directory(dir).create(recursive: true);
      writeSnapshotTree(dir, store.toSnapshot());

      final host = Platform.localHostname;
      final result = await _channel.invokeMethod<String>(
        'commitPush',
        _args(
          dir,
          message: migrating
              ? migrationCommitMessage
              : 'sync: ${host.isEmpty ? 'android' : host} ${DateTime.now().toUtc().toIso8601String()}',
        ),
      );
      if (result != 'rejected') return;
      lastReject = result;
    }
    throw 'envoi impossible : le dépôt a changé pendant la synchronisation (${lastReject ?? ''}), réessaie';
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
