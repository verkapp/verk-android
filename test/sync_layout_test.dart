import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_android/snapshot.dart';
import 'package:todo_android/store.dart';
import 'package:todo_android/sync_layout.dart';

/// test/fixtures/layout3 a été écrit par writeSnapshotTree() du desktop (Go) :
/// l'app doit le relire et le réécrire à l'octet près.
const fixture = 'test/fixtures/layout3';

Map<String, String> files(String dir) {
  final out = <String, String>{};
  for (final e in Directory(dir).listSync(recursive: true)) {
    if (e is File) {
      out[e.path.substring(dir.length + 1)] = e.readAsStringSync();
    }
  }
  return out;
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('layout'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('lit le dépôt écrit par le desktop', () {
    final repo = readRepoSnapshot(
      fixture,
      DateTime.now().millisecondsSinceEpoch,
    );
    expect(repo.legacy, isFalse);
    final s = repo.snapshot;
    expect(s.profiles.map((p) => p['id']), ['p-perso', 'p-travail']);
    expect(s.profiles.first['autoDeferAt'], '18:30');
    expect(s.tasks.map((t) => t['id']), ['t-a', 't-b', 't-c']);
    expect(s.tasks.first['wontDo'], isTrue);
    expect(s.tasks[1]['title'], 'Courses <bio> & "marché"\nligne 2 é ✓');
    expect(s.subtasks.map((x) => x['id']), ['s1', 's2']);
    expect(s.subtasks.first['taskId'], 't-b');
    expect(s.images.single['taskId'], 't-b');
    expect(s.tombstones, hasLength(2));
  });

  test('réécrit le dépôt du desktop à l\'octet près', () {
    final s = readSnapshotTree(fixture);
    writeSnapshotTree(tmp.path, s);
    expect(files(tmp.path), files(fixture));
  });

  test('aller-retour par le store sans changer un octet', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TodoStore(await SharedPreferences.getInstance());
    store.adoptRemote(readSnapshotTree(fixture));
    writeSnapshotTree(tmp.path, store.toSnapshot());
    expect(files(tmp.path), files(fixture));
  });

  test('migre un todo.json au format 2', () {
    final legacy = Snapshot(
      profiles: [
        {
          'id': 'p1',
          'name': 'Perso',
          'color': '#7b6cf0',
          'position': 0,
          'createdAt': 1,
          'updatedAt': 1,
        },
      ],
      tasks: [
        {
          'id': 't1',
          'profileId': 'p1',
          'title': 'Ancienne',
          'description': '',
          'done': false,
          'position': 0,
          'createdAt': 1,
          'dueAt': null,
          'completedAt': null,
          'startedAt': null,
          'timeSpent': 0,
          'updatedAt': 5,
        },
      ],
    );
    File('${tmp.path}/todo.json').writeAsStringSync(legacy.encode());

    final repo = readRepoSnapshot(
      tmp.path,
      DateTime.now().millisecondsSinceEpoch,
    );
    expect(repo.legacy, isTrue);
    expect(repo.snapshot.tasks.single['title'], 'Ancienne');

    writeSnapshotTree(tmp.path, repo.snapshot);
    expect(File('${tmp.path}/profiles/p1/tasks/t1.json').existsSync(), isTrue);
    final again = readRepoSnapshot(
      tmp.path,
      DateTime.now().millisecondsSinceEpoch,
    );
    expect(again.legacy, isFalse);
    expect(again.snapshot.sameAs(repo.snapshot), isTrue);
  });

  test('refuse un dépôt d\'un format plus récent', () {
    File('${tmp.path}/todo.json').writeAsStringSync('{"version": 4}');
    expect(
      () => readRepoSnapshot(tmp.path, 0),
      throwsA(isA<FormatException>()),
    );
  });

  test('supprime les fichiers des tâches disparues ou déplacées', () {
    final s = readSnapshotTree(fixture);
    writeSnapshotTree(tmp.path, s);

    // t-c disparaît, t-b passe dans le profil travail : p-perso n'a plus de tâches.
    s.tasks.removeWhere((t) => t['id'] == 't-c');
    s.tasks.firstWhere((t) => t['id'] == 't-b')['profileId'] = 'p-travail';
    writeSnapshotTree(tmp.path, s);

    final now = files(tmp.path).keys.toSet();
    expect(now, contains('profiles/p-travail/tasks/t-b.json'));
    expect(now, isNot(contains('profiles/p-perso/tasks/t-b.json')));
    expect(now, isNot(contains('profiles/p-travail/tasks/t-c.json')));
    expect(
      Directory('${tmp.path}/profiles/p-perso/tasks').existsSync(),
      isFalse,
    );
    expect(now, contains('profiles/p-perso/profile.json'));
  });

  test('échappe comme Go', () {
    final input = {'t': '<a & b>${String.fromCharCode(0x2028)}'};
    expect(goJson(input), '{\n  "t": "\\u003ca \\u0026 b\\u003e\\u2028"\n}\n');
  });
}
