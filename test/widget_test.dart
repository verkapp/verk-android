import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_android/store.dart';

void main() {
  test('création, terminaison et historique', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TodoStore(await SharedPreferences.getInstance());
    final t = store.createTask('Écrire les tests');
    expect(store.openTasks, hasLength(1));
    store.addSubtask(t, 'Une sous-tâche');
    store.setDone(t, true);
    expect(store.openTasks, isEmpty);
    expect(store.doneToday, hasLength(1));
    expect(store.history, hasLength(1));
  });
}
