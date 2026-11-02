import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_android/snapshot.dart';
import 'package:todo_android/store.dart';

Map<String, dynamic> task(String id, int updated, {String title = 't', String profile = 'p1', int? due}) => {
      'id': id, 'profileId': profile, 'title': title, 'description': '', 'done': false, 'position': 0,
      'createdAt': 1, 'dueAt': due, 'completedAt': null, 'startedAt': null, 'timeSpent': 0, 'updatedAt': updated,
    };
Map<String, dynamic> profile(String id, int updated, {int pos = 0}) =>
    {'id': id, 'name': id, 'color': '#7b6cf0', 'position': pos, 'createdAt': 1, 'updatedAt': updated};
Map<String, dynamic> sub(String id, String taskId, int updated) =>
    {'id': id, 'taskId': taskId, 'title': id, 'done': false, 'position': 0, 'updatedAt': updated};
Map<String, dynamic> tomb(String kind, String id, int at, {String taskId = ''}) =>
    {'kind': kind, 'id': id, if (taskId.isNotEmpty) 'taskId': taskId, 'deletedAt': at};

void main() {
  final now = DateTime.now().millisecondsSinceEpoch;
  final base = now - 10 * 24 * 3600 * 1000; // il y a 10 jours : dans la fenêtre de rétention

  test('le plus récent gagne, les deux côtés convergent', () {
    final a = Snapshot(profiles: [profile('p1', 1)], tasks: [task('t1', base + 10, title: 'local')]);
    final b = Snapshot(profiles: [profile('p1', 1)], tasks: [task('t1', base + 20, title: 'distant')]);
    final m1 = mergeSnapshots(a, b, now), m2 = mergeSnapshots(b, a, now);
    expect(m1.tasks.single['title'], 'distant');
    expect(m1.sameAs(m2), isTrue);
  });

  test('une suppression plus récente l\'emporte, une édition postérieure ressuscite', () {
    final local = Snapshot(profiles: [profile('p1', 1)], tasks: [task('t1', base + 10)]);
    final remoteDeleted = Snapshot(profiles: [profile('p1', 1)], tombstones: [tomb('task', 't1', base + 50)]);
    expect(mergeSnapshots(local, remoteDeleted, now).tasks, isEmpty);

    final edited = Snapshot(profiles: [profile('p1', 1)], tasks: [task('t1', base + 60)]);
    expect(mergeSnapshots(edited, remoteDeleted, now).tasks, hasLength(1));
  });

  test('une sous-tâche modifiée après la suppression de sa tâche la fait revivre', () {
    final local = Snapshot(profiles: [profile('p1', 1)], tasks: [task('t1', base + 10)], subtasks: [sub('s1', 't1', base + 70)]);
    final remote = Snapshot(profiles: [profile('p1', 1)], tombstones: [tomb('task', 't1', base + 50)]);
    final m = mergeSnapshots(local, remote, now);
    expect(m.tasks, hasLength(1));
    expect(m.subtasks, hasLength(1));
  });

  test('les tâches d\'un profil supprimé ailleurs passent au profil restant', () {
    final local = Snapshot(profiles: [profile('p1', 1), profile('p2', 1, pos: 1)], tasks: [task('t1', base + 10, profile: 'p2')]);
    final remote = Snapshot(profiles: [profile('p1', 1)], tombstones: [tomb('profile', 'p2', base + 50)]);
    expect(mergeSnapshots(local, remote, now).tasks.single['profileId'], 'p1');
  });

  test('les suppressions de plus de 180 jours sont purgées', () {
    final old = now - 181 * 24 * 3600 * 1000;
    final m = mergeSnapshots(Snapshot(tombstones: [tomb('task', 'x', old)]), Snapshot(), now);
    expect(m.tombstones, isEmpty);
  });

  test('les images du desktop traversent la fusion', () {
    final img = {'id': 'i1', 'taskId': 't1', 'name': 'a.png', 'file': 'x.png', 'createdAt': 1, 'updatedAt': 5};
    final remote = Snapshot(profiles: [profile('p1', 1)], tasks: [task('t1', 1)], images: [img]);
    final m = mergeSnapshots(Snapshot(profiles: [profile('p1', 1)]), remote, now);
    expect(m.images.single['file'], 'x.png');
  });

  test('lecture/écriture du todo.json au format du desktop', () {
    const desktop = '''{
  "version": 2,
  "profiles": [{"id":"p1","name":"Perso","color":"#7b6cf0","position":0,"createdAt":1,"updatedAt":2}],
  "tasks": [{"id":"t1","profileId":"p1","title":"Écrire","description":"","done":true,"position":-3,"createdAt":1,"dueAt":null,"completedAt":9,"startedAt":null,"timeSpent":0,"updatedAt":9}],
  "subtasks": [{"id":"s1","taskId":"t1","title":"a","done":false,"position":0,"updatedAt":9}],
  "images": [],
  "tombstones": [{"kind":"task","id":"gone","deletedAt":5}]
}''';
    final snap = Snapshot.decode(desktop);
    expect(snap.tasks.single['position'], -3);
    final again = Snapshot.decode(snap.encode());
    expect(again.sameAs(snap), isTrue);
    expect(() => Snapshot.decode('{"version": 99}'), throwsFormatException);
  });

  test('le store exporte et réimporte un instantané sans perte', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TodoStore(await SharedPreferences.getInstance());
    final t = store.createTask('Hello');
    store.addSubtask(t, 'Sub');
    final dead = store.createTask('À supprimer');
    store.deleteTask(dead);
    final snap = store.toSnapshot();
    expect(snap.tombstones.single['id'], dead.id);

    SharedPreferences.setMockInitialValues({});
    final other = TodoStore(await SharedPreferences.getInstance());
    other.adoptRemote(snap);
    expect(other.toSnapshot().sameAs(snap), isTrue);
    expect(other.tasks.single.subtasks.single.title, 'Sub');
  });

  test('supprimer un profil déplace ses tâches', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TodoStore(await SharedPreferences.getInstance());
    final second = store.orderedProfiles[1];
    final t = store.createTask('Pro', profileId: second.id);
    store.deleteProfile(second);
    expect(store.tasks.single.profileId, store.profiles.single.id);
    expect(t.profileId, store.profiles.single.id);
  });
}
