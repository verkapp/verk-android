import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_android/dates.dart';
import 'package:todo_android/snapshot.dart';
import 'package:todo_android/store.dart';
import 'package:todo_android/sync_layout.dart';

/// Étiquettes, créneaux et durées ajoutés par le desktop : l'app ne doit jamais
/// les perdre. test/fixtures/layout3_tags a été écrit par writeSnapshotTree()
/// du desktop (Go).
const fixture = 'test/fixtures/layout3_tags';

Map<String, String> files(String dir) => {
  for (final e in Directory(dir).listSync(recursive: true))
    if (e is File) e.path.substring(dir.length + 1): e.readAsStringSync(),
};

Future<TodoStore> emptyStore() async {
  SharedPreferences.setMockInitialValues({});
  return TodoStore(await SharedPreferences.getInstance());
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('tags'));
  tearDown(() => tmp.deleteSync(recursive: true));

  final now = DateTime.now().millisecondsSinceEpoch;

  test('réécrit tags.json et les nouveaux champs à l\'octet près', () {
    writeSnapshotTree(tmp.path, readSnapshotTree(fixture));
    expect(files(tmp.path), files(fixture));
  });

  test('aller-retour par le store et après redémarrage', () async {
    final store = await emptyStore();
    store.adoptRemote(readSnapshotTree(fixture));
    final prefs = await SharedPreferences.getInstance();
    final restarted = TodoStore(prefs);
    writeSnapshotTree(tmp.path, restarted.toSnapshot());
    expect(files(tmp.path), files(fixture));
  });

  test('modifier une tâche garde créneau, durée et étiquettes', () async {
    final store = await emptyStore();
    store.adoptRemote(readSnapshotTree(fixture));
    final t = store.tasks.firstWhere((t) => t.id == 't1');
    store.updateTask(t, title: 'Renommée', description: '', dueAt: t.dueAt);
    store.setDone(t, true);
    writeSnapshotTree(tmp.path, store.toSnapshot());
    final again = readSnapshotTree(tmp.path);
    final saved = again.tasks.firstWhere((t) => t['id'] == 't1');
    expect(saved['plannedAt'], 1764054000000);
    expect(saved['duration'], 90);
    expect(saved['tags'], 'g2,g1');
    expect(again.tags.map((g) => g['id']), ['g1', 'g2']);
  });

  test('une copie locale sans ces champs ne les efface pas à la fusion', () {
    // Ce que garde une version précédente de l'app : mêmes updatedAt.
    final remote = readSnapshotTree(fixture);
    final local = readSnapshotTree(fixture)..tags.clear();
    for (final t in local.tasks) {
      t
        ..remove('plannedAt')
        ..remove('duration')
        ..remove('tags');
    }
    for (final merged in [
      mergeSnapshots(local, remote, now),
      mergeSnapshots(remote, local, now),
    ]) {
      final t1 = merged.tasks.firstWhere((t) => t['id'] == 't1');
      expect(t1['tags'], 'g2,g1');
      expect(t1['plannedAt'], 1764054000000);
      expect(merged.tags, hasLength(2));
    }
  });

  test('une étiquette supprimée ailleurs quitte les tâches', () {
    final local = readSnapshotTree(fixture);
    final remote = Snapshot(
      tombstones: [
        {'kind': 'tag', 'id': 'g1', 'deletedAt': now},
        {'kind': 'tag', 'id': 'g2', 'deletedAt': now},
      ],
    );
    final merged = mergeSnapshots(local, remote, now);
    expect(merged.tags, isEmpty);
    expect(merged.tasks.any((t) => t.containsKey('tags')), isFalse);

    writeSnapshotTree(tmp.path, local);
    writeSnapshotTree(tmp.path, merged);
    expect(File('${tmp.path}/tags.json').existsSync(), isFalse);
  });

  test('créer et poser une étiquette', () async {
    final store = await emptyStore();
    final tag = store.createTag('  Très   urgent ')!;
    expect(tag.name, 'Très urgent');
    expect(store.createTag('très urgent'), same(tag));
    final t = store.createTask('Avec étiquette', tags: [tag.id, tag.id]);
    expect(store.tagsOf(t), [tag]);
    expect(store.toSnapshot().tasks.single['tags'], tag.id);
  });

  test('reporter une tâche déplace aussi son créneau', () async {
    final store = await emptyStore();
    final today = startOfDay(DateTime.now());
    final due = today.copyWith(hour: 23, minute: 59).millisecondsSinceEpoch;
    final t = store.createTask('Planifiée', dueAt: due);
    t.plannedAt = today.copyWith(hour: 9).millisecondsSinceEpoch;
    store.defer(t);
    expect(dt(t.plannedAt!).hour, 9);
    expect(isSameDay(dt(t.plannedAt!), dt(t.dueAt!)), isTrue);
  });
}
