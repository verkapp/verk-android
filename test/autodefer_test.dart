import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_android/dates.dart';
import 'package:todo_android/models.dart';
import 'package:todo_android/snapshot.dart';
import 'package:todo_android/store.dart';

DateTime at(int day, int hour, int minute) =>
    DateTime(2026, 11, day, hour, minute);
int ms(DateTime d) => d.millisecondsSinceEpoch;

Task t(String id, {String profile = 'p', DateTime? due, bool done = false}) =>
    Task(
      id: id,
      profileId: profile,
      title: id,
      createdAt: 1,
      updatedAt: 1,
      done: done,
      dueAt: due == null ? null : ms(due),
    );

void main() {
  test('parseClock', () {
    expect(parseClock('7:30')?.text, '07:30');
    expect(parseClock(' 23:59 ')?.text, '23:59');
    for (final bad in ['', '18', '24:00', '12:60', '12:5', 'ab:cd', '1:2:3']) {
      expect(parseClock(bad), isNull, reason: bad);
    }
  });

  test('dernière heure de report et jour de reprise', () {
    expect(lastCutoff(at(24, 19, 0), 18, 0), at(24, 18, 0));
    expect(lastCutoff(at(24, 9, 0), 18, 0), at(23, 18, 0));
    // mar→mer, ven→lun, sam→lun, dim→lun
    for (final c in [(24, 25), (27, 30), (28, 30), (29, 30)]) {
      expect(resumeDayFrom(at(c.$1, 18, 0)), at(c.$2, 0, 0));
    }
  });

  test('tâches déplacées par le report, comme sur le desktop', () {
    final cutoff = at(27, 18, 0); // vendredi : vers lundi 30
    final moves = autoDeferMoves(
      [
        t('overdue', due: at(25, 9, 30)),
        t('today-no-time', due: at(27, 23, 59)),
        t('today-before', due: at(27, 17, 0)),
        t('today-at-cutoff', due: at(27, 18, 0)),
        t('today-evening', due: at(27, 20, 0)),
        t('tomorrow', due: at(28, 10, 0)),
        t('no-due'),
        t('done', done: true, due: at(27, 9, 0)),
        t('other-profile', profile: 'q', due: at(27, 9, 0)),
      ],
      'p',
      cutoff,
    );
    expect(moves, {
      'overdue': ms(at(30, 9, 30)),
      'today-no-time': ms(at(30, 23, 59)),
      'today-before': ms(at(30, 17, 0)),
      'today-at-cutoff': ms(at(30, 18, 0)),
    });
  });

  test('le store applique le report une fois par heure passée', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TodoStore(await SharedPreferences.getInstance());
    final p = store.orderedProfiles.first;
    final task = store.createTask(
      'Courses',
      dueAt: ms(at(24, 23, 59)),
      profileId: p.id,
    );

    store.setProfileAutoDefer(p, '18:00');
    expect(p.autoDeferAt, '18:00');
    // Changer le réglage ne déplace rien sur-le-champ.
    expect(store.runAutoDefer(DateTime.now()).count, 0);

    // Le dernier passage est « maintenant » : on simule un passage antérieur.
    final prefs = await SharedPreferences.getInstance();
    prefs.setString('todo.autodefer.v1', '{"${p.id}": ${ms(at(24, 9, 0))}}');
    final r = store.runAutoDefer(at(24, 19, 0));
    expect(r.count, 1);
    expect(r.day, at(25, 0, 0));
    expect(task.dueAt, ms(at(25, 23, 59)));
    expect(store.runAutoDefer(at(24, 19, 30)).count, 0);
  });

  test('« pas à faire » et heure de report traversent l\'instantané', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TodoStore(await SharedPreferences.getInstance());
    final p = store.orderedProfiles.first;
    final dropped = store.createTask('Réparer le vélo');
    store.createTask('Écrire');
    store.setWontDo(dropped);
    store.setProfileAutoDefer(p, '18:30');

    expect(store.completedTasks, isEmpty);
    expect(store.doneTasks.single.id, dropped.id);
    expect(store.stats.doneToday, 0);

    final snap = Snapshot.decode(store.toSnapshot().encode());
    final task = snap.tasks.firstWhere((t) => t['id'] == dropped.id);
    expect(task['wontDo'], isTrue);
    expect(task['done'], isTrue);
    // Champs omis quand ils sont vides, comme le desktop.
    expect(snap.tasks.where((t) => t.containsKey('wontDo')), hasLength(1));
    expect(snap.profiles.first['autoDeferAt'], '18:30');
    expect(snap.profiles[1].containsKey('autoDeferAt'), isFalse);

    SharedPreferences.setMockInitialValues({});
    final other = TodoStore(await SharedPreferences.getInstance());
    other.adoptRemote(snap);
    expect(other.toSnapshot().sameAs(snap), isTrue);

    // Rouvrir efface le marqueur.
    store.setDone(dropped, false);
    expect(dropped.wontDo, isFalse);
    expect(
      store.toSnapshot().tasks.any((t) => t.containsKey('wontDo')),
      isFalse,
    );
  });

  test('ordre des champs identique au desktop', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TodoStore(await SharedPreferences.getInstance());
    store.setWontDo(store.createTask('x'));
    store.setProfileAutoDefer(store.orderedProfiles.first, '18:00');
    final snap = store.toSnapshot();
    final keys = snap.tasks.single.keys.toList();
    expect(keys.indexOf('wontDo'), keys.indexOf('done') + 1);
    expect(snap.profiles.first.keys.last, 'autoDeferAt');
  });
}
