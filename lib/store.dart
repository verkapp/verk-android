import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'dates.dart';
import 'models.dart';
import 'snapshot.dart';
import 'theme.dart';

enum TaskFilter { all, overdue, today, undated }

class Stats {
  final int open, dueToday, overdue, doneToday, completion;
  const Stats(
    this.open,
    this.dueToday,
    this.overdue,
    this.doneToday,
    this.completion,
  );
}

/// État de l'application, persisté en local (local-first, comme l'app desktop).
/// Chaque modification met à jour `updatedAt` et déclenche [onLocalChange],
/// que la synchronisation utilise pour planifier un envoi.
class TodoStore extends ChangeNotifier {
  static const _dataKey = 'todo.data.v2';
  static const _syncKey = 'todo.sync.v1';

  /// Dernier passage du report automatique, par profil. Propre à l'appareil
  /// (jamais synchronisé), comme `auto_defer_last_<id>` sur le desktop.
  static const _autoDeferKey = 'todo.autodefer.v1';
  static const _uuid = Uuid();

  /// Sections repliées des listes, propres à l'appareil.
  static const _collapsedKey = 'todo.collapsed.v1';

  static const maxTagName = 32;
  static const maxTaskTags = 12;
  static const tagColors = [
    '#7b6cf0',
    '#4aa985',
    '#559fe0',
    '#ea8a62',
    '#dd7ba2',
    '#d3a640',
    '#8a8f98',
    '#e06a6a',
  ];

  final SharedPreferences _prefs;
  List<Task> tasks = [];
  List<Profile> profiles = [];
  List<Tag> tags = [];
  List<Tombstone> tombstones = [];
  List<Map<String, dynamic>> images =
      []; // images du desktop : conservées telles quelles
  Settings settings = Settings();
  SyncConfig sync = SyncConfig();
  String? activeProfileId; // null = tous les profils
  /// Vrai tant que l'utilisateur n'a rien modifié : permet d'adopter les données d'un dépôt existant
  /// au premier sync, sans dupliquer les profils de départ.
  bool pristine = true;

  VoidCallback? onLocalChange;

  TodoStore(this._prefs) {
    _load();
  }

  // ---------------------------------------------------------------- persistance

  void _load() {
    final raw = _prefs.getString(_dataKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _fromSnapshot(Snapshot.decode(jsonEncode(j['snapshot'])));
        settings = Settings.fromJson(
          Map<String, dynamic>.from(j['settings'] ?? {}),
        );
        activeProfileId = j['activeProfileId'];
        pristine = j['pristine'] ?? false;
      } catch (_) {
        tasks = [];
        profiles = [];
      }
    }
    final rawSync = _prefs.getString(_syncKey);
    if (rawSync != null) {
      try {
        sync = SyncConfig.fromJson(jsonDecode(rawSync) as Map<String, dynamic>);
      } catch (_) {}
    }
    if (profiles.isEmpty) _seedProfiles();
    if (activeProfileId != null &&
        !profiles.any((p) => p.id == activeProfileId)) {
      activeProfileId = null;
    }
  }

  Set<String> get collapsedSections =>
      (_prefs.getStringList(_collapsedKey) ?? const []).toSet();

  void toggleSection(String key) {
    final set = collapsedSections;
    if (!set.remove(key)) set.add(key);
    _prefs.setStringList(_collapsedKey, set.toList());
    notifyListeners();
  }

  void _seedProfiles() {
    final now = nowMs();
    profiles = [
      Profile(
        id: _uuid.v4(),
        name: 'Perso',
        color: toHex(profileColors[0]),
        position: 0,
        createdAt: now,
        updatedAt: now,
      ),
      Profile(
        id: _uuid.v4(),
        name: 'Travail',
        color: toHex(profileColors[1]),
        position: 1,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }

  void _persist() {
    _prefs.setString(
      _dataKey,
      jsonEncode({
        'snapshot': toSnapshot().body(),
        'settings': settings.toJson(),
        'activeProfileId': activeProfileId,
        'pristine': pristine,
      }),
    );
  }

  /// Modification faite par l'utilisateur.
  void _save() {
    pristine = false;
    _persist();
    notifyListeners();
    onLocalChange?.call();
  }

  /// Réglages et profil actif : propres à l'appareil, ils ne déclenchent pas de synchronisation.
  void _saveLocalOnly() {
    _persist();
    notifyListeners();
  }

  void saveSync(SyncConfig c) {
    sync = c;
    _prefs.setString(_syncKey, jsonEncode(c.toJson()));
    notifyListeners();
  }

  // ---------------------------------------------------------------- instantané

  Snapshot toSnapshot() {
    final subs = <Map<String, dynamic>>[];
    for (final t in tasks) {
      for (var i = 0; i < t.subtasks.length; i++) {
        final s = t.subtasks[i];
        subs.add({
          'id': s.id,
          'taskId': t.id,
          'title': s.title,
          'done': s.done,
          'position': i,
          'updatedAt': s.updatedAt,
        });
      }
    }
    final snap = Snapshot(
      tags: [
        for (final g in tags)
          {
            'id': g.id,
            'name': g.name,
            'color': g.color,
            'position': g.position,
            'createdAt': g.createdAt,
            'updatedAt': g.updatedAt,
          },
      ],
      profiles: [
        for (final p in profiles)
          {
            'id': p.id,
            'name': p.name,
            'color': p.color,
            'position': p.position,
            'createdAt': p.createdAt,
            'updatedAt': p.updatedAt,
            // Omis quand vide, comme le desktop, pour garder des instantanés identiques.
            if (p.autoDeferAt.isNotEmpty) 'autoDeferAt': p.autoDeferAt,
          },
      ],
      tasks: [
        for (final t in tasks)
          {
            'id': t.id,
            'profileId': t.profileId,
            'title': t.title,
            'description': t.description,
            'done': t.done,
            if (t.done && t.wontDo) 'wontDo': true,
            'position': t.position,
            'createdAt': t.createdAt,
            'dueAt': t.dueAt,
            if (t.plannedAt != null) 'plannedAt': t.plannedAt,
            if (t.duration != 0) 'duration': t.duration,
            if (t.tags.isNotEmpty) 'tags': t.tags.join(','),
            'completedAt': t.completedAt,
            'startedAt': t.startedAt,
            'timeSpent': t.timeSpent,
            'updatedAt': t.updatedAt,
          },
      ],
      subtasks: subs,
      images: images,
      tombstones: [
        for (final t in tombstones)
          {
            'kind': t.kind,
            'id': t.id,
            if (t.taskId.isNotEmpty) 'taskId': t.taskId,
            'deletedAt': t.deletedAt,
          },
      ],
    );
    // Ordre canonique, identique au desktop, pour que deux instantanés soient comparables.
    snap.profiles.sort((a, b) {
      final p = (a['position'] as int).compareTo(b['position'] as int);
      if (p != 0) return p;
      final c = (a['createdAt'] as int).compareTo(b['createdAt'] as int);
      return c != 0 ? c : (a['id'] as String).compareTo(b['id'] as String);
    });
    snap.tags.sort(compareTags);
    snap.tasks.sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    snap.subtasks.sort((a, b) {
      if (a['taskId'] != b['taskId']) {
        return (a['taskId'] as String).compareTo(b['taskId'] as String);
      }
      final p = (a['position'] as int).compareTo(b['position'] as int);
      return p != 0 ? p : (a['id'] as String).compareTo(b['id'] as String);
    });
    snap.tombstones.sort((a, b) {
      if (a['kind'] != b['kind']) {
        return (a['kind'] as String).compareTo(b['kind'] as String);
      }
      return (a['id'] as String).compareTo(b['id'] as String);
    });
    return snap;
  }

  void _fromSnapshot(Snapshot s) {
    int i(Object? v) => (v as num?)?.toInt() ?? 0;
    int? oi(Object? v) => (v as num?)?.toInt();
    final subsByTask = <String, List<Map<String, dynamic>>>{};
    for (final sub in s.subtasks) {
      subsByTask.putIfAbsent(sub['taskId'] as String, () => []).add(sub);
    }
    profiles = [
      for (final p in s.profiles)
        Profile(
          id: p['id'],
          name: p['name'] ?? '',
          color: p['color'] ?? '#7b6cf0',
          position: i(p['position']),
          createdAt: i(p['createdAt']),
          updatedAt: i(p['updatedAt']),
          autoDeferAt: p['autoDeferAt'] ?? '',
        ),
    ];
    tasks = [
      for (final t in s.tasks)
        Task(
          id: t['id'],
          profileId: t['profileId'] ?? '',
          title: t['title'] ?? '',
          description: t['description'] ?? '',
          done: t['done'] ?? false,
          wontDo: (t['done'] ?? false) && (t['wontDo'] ?? false),
          position: i(t['position']),
          createdAt: i(t['createdAt']),
          dueAt: oi(t['dueAt']),
          plannedAt: oi(t['plannedAt']),
          duration: i(t['duration']),
          tags: ((t['tags'] ?? '') as String)
              .split(',')
              .where((id) => id.isNotEmpty)
              .toList(),
          completedAt: oi(t['completedAt']),
          startedAt: oi(t['startedAt']),
          timeSpent: i(t['timeSpent']),
          updatedAt: i(t['updatedAt']),
          subtasks: [
            for (final sub
                in (subsByTask[t['id']] ?? [])..sort(
                  (a, b) => i(a['position']).compareTo(i(b['position'])),
                ))
              Subtask(
                id: sub['id'],
                title: sub['title'] ?? '',
                done: sub['done'] ?? false,
                updatedAt: i(sub['updatedAt']),
              ),
          ],
        ),
    ];
    tags = [
      for (final g in s.tags)
        Tag(
          id: g['id'],
          name: g['name'] ?? '',
          color: g['color'] ?? '#7b6cf0',
          position: i(g['position']),
          createdAt: i(g['createdAt']),
          updatedAt: i(g['updatedAt']),
        ),
    ];
    tombstones = [
      for (final t in s.tombstones)
        Tombstone(t['kind'], t['id'], t['taskId'] ?? '', i(t['deletedAt'])),
    ];
    images = s.images;
  }

  /// Applique un instantané fusionné. Un chrono en cours sur cet appareil reste local :
  /// importer un `startedAt` distant lancerait des chronos fantômes partout.
  void applyMerged(Snapshot merged, {bool keepRunningTimers = true}) {
    final running = {
      for (final t in tasks)
        if (t.startedAt != null && !t.done) t.id: t.startedAt!,
    };
    _fromSnapshot(merged);
    for (final t in tasks) {
      t.startedAt = keepRunningTimers ? running[t.id] : null;
    }
    if (profiles.isEmpty) _seedProfiles();
    if (activeProfileId != null &&
        !profiles.any((p) => p.id == activeProfileId)) {
      activeProfileId = null;
    }
    _persist();
    notifyListeners();
  }

  /// Premier sync d'un appareil vierge : on adopte le dépôt tel quel.
  void adoptRemote(Snapshot remote) {
    _fromSnapshot(remote);
    for (final t in tasks) {
      t.startedAt = null;
    }
    pristine = false;
    if (profiles.isEmpty) _seedProfiles();
    activeProfileId = null;
    _persist();
    notifyListeners();
  }

  // ---------------------------------------------------------------- vues

  Profile? get activeProfile => activeProfileId == null
      ? null
      : profiles.firstWhere(
          (p) => p.id == activeProfileId,
          orElse: () => profiles.first,
        );

  Profile profileOf(String id) =>
      profiles.firstWhere((p) => p.id == id, orElse: () => profiles.first);

  List<Profile> get orderedProfiles =>
      [...profiles]..sort((a, b) => a.position.compareTo(b.position));

  List<Task> get scoped => activeProfileId == null
      ? tasks
      : tasks.where((t) => t.profileId == activeProfileId).toList();

  List<Task> get openTasks =>
      scoped.where((t) => !t.done).toList()..sort(compareOpen);
  List<Task> get startedTasks =>
      openTasks.where((t) => t.startedAt != null).toList();
  List<Task> get idleTasks =>
      openTasks.where((t) => t.startedAt == null).toList();

  List<Task> get doneToday =>
      scoped
          .where(
            (t) =>
                t.done &&
                t.completedAt != null &&
                isSameDay(dt(t.completedAt!), DateTime.now()),
          )
          .toList()
        ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));

  List<Task> get doneTasks =>
      scoped.where((t) => t.done && t.completedAt != null).toList()
        ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));

  /// Tâches fermées réellement faites (sans les « pas à faire »).
  List<Task> get completedTasks => doneTasks.where((t) => !t.wontDo).toList();

  Map<String, List<Task>> get history {
    final out = <String, List<Task>>{};
    for (final t in doneTasks) {
      out.putIfAbsent(dayKey(t.completedAt!), () => []).add(t);
    }
    return out;
  }

  Stats get stats {
    final now = nowMs();
    final open = scoped.where((t) => !t.done).toList();
    final done = doneToday.where((t) => !t.wontDo).length;
    final due = open.where((t) => isDueToday(t) && !isOverdue(t, now)).length;
    final over = open.where((t) => isOverdue(t, now)).length;
    final denom = done + due + over;
    return Stats(
      open.length,
      due,
      over,
      done,
      denom == 0 ? 0 : (done * 100 / denom).round(),
    );
  }

  // ---------------------------------------------------------------- tâches

  int _topPosition(String profileId) {
    final ps = tasks
        .where((t) => t.profileId == profileId)
        .map((t) => t.position);
    return ps.isEmpty ? 0 : ps.reduce((a, b) => a < b ? a : b) - 1;
  }

  void _tomb(String kind, String id, [String taskId = '']) {
    tombstones.removeWhere((t) => t.kind == kind && t.id == id);
    tombstones.add(Tombstone(kind, id, taskId, nowMs()));
  }

  Task createTask(
    String title, {
    String description = '',
    int? dueAt,
    String? profileId,
    List<String> tags = const [],
  }) {
    final pid = profileId ?? activeProfileId ?? orderedProfiles.first.id;
    final now = nowMs();
    final t = Task(
      id: _uuid.v4(),
      profileId: pid,
      title: title.trim(),
      description: description.trim(),
      createdAt: now,
      updatedAt: now,
      dueAt: dueAt,
      tags: _cleanTags(tags),
      position: _topPosition(pid),
    );
    tasks.add(t);
    _save();
    return t;
  }

  void updateTask(
    Task t, {
    required String title,
    required String description,
    int? dueAt,
    String? profileId,
    List<String>? tags,
  }) {
    if (tags != null) t.tags = _cleanTags(tags);
    t.title = title.trim();
    t.description = description.trim();
    t.dueAt = dueAt;
    if (profileId != null && profileId != t.profileId) {
      t.profileId = profileId;
      t.position = _topPosition(profileId);
    }
    t.updatedAt = nowMs();
    _save();
  }

  void setDone(Task t, bool done) {
    t.done = done;
    t.wontDo = false;
    if (done) {
      t.completedAt = nowMs();
      if (t.startedAt != null) {
        t.timeSpent = elapsedMs(t);
        t.startedAt = null;
      }
    } else {
      t.completedAt = null;
    }
    t.updatedAt = nowMs();
    _save();
  }

  /// Ferme une tâche sans la faire. Comme [setDone], arrête le chrono mais laisse
  /// les sous-tâches telles quelles. La rouvrir passe par `setDone(t, false)`.
  void setWontDo(Task t) {
    final now = nowMs();
    if (t.startedAt != null) {
      t.timeSpent = elapsedMs(t);
      t.startedAt = null;
    }
    t.done = true;
    t.wontDo = true;
    t.completedAt = now;
    t.updatedAt = now;
    _save();
  }

  void toggleStarted(Task t) {
    if (t.startedAt != null) {
      t.timeSpent = elapsedMs(t);
      t.startedAt = null;
    } else {
      t.startedAt = nowMs();
    }
    t.updatedAt = nowMs();
    _save();
  }

  /// Reprendre demain (ou lundi) : reporte l'échéance et met en pause.
  String defer(Task t) {
    final day = resumeDay();
    final due = resumeDueAt(t);
    // Le créneau suit l'échéance ; sans échéance, il passe au jour de reprise.
    final planned = t.plannedAt;
    if (planned != null) {
      t.plannedAt =
          planned +
          (t.dueAt != null
              ? due - t.dueAt!
              : day.date.difference(startOfDay(dt(planned))).inMilliseconds);
    }
    t.dueAt = due;
    if (t.startedAt != null) {
      t.timeSpent = elapsedMs(t);
      t.startedAt = null;
    }
    t.updatedAt = nowMs();
    _save();
    return day.label;
  }

  void deleteTask(Task t) {
    tasks.remove(t);
    _tomb('task', t.id);
    _save();
  }

  /// Réordonne [ordered] en réutilisant le même jeu de positions.
  void reorder(List<Task> ordered) {
    final base = ordered.map((t) => t.position).reduce((a, b) => a < b ? a : b);
    final now = nowMs();
    for (var i = 0; i < ordered.length; i++) {
      if (ordered[i].position != base + i) {
        ordered[i].position = base + i;
        ordered[i].updatedAt = now;
      }
    }
    _save();
  }

  // ---------------------------------------------------------------- étiquettes

  List<String> _cleanTags(List<String> ids) =>
      ids.where((id) => id.isNotEmpty).toSet().take(maxTaskTags).toList();

  /// Les étiquettes d'une tâche, dans son ordre ; les inconnues sont ignorées.
  List<Tag> tagsOf(Task t) {
    final byId = {for (final g in tags) g.id: g};
    return [for (final id in t.tags) ?byId[id]];
  }

  /// Crée une étiquette, ou renvoie celle qui porte déjà ce nom (sans la casse).
  Tag? createTag(String name) {
    var clean = name.trim().split(RegExp(r'\s+')).join(' ');
    if (clean.length > maxTagName) clean = clean.substring(0, maxTagName);
    if (clean.isEmpty) return null;
    for (final g in tags) {
      if (g.name.toLowerCase() == clean.toLowerCase()) return g;
    }
    final now = nowMs();
    final tag = Tag(
      id: _uuid.v4(),
      name: clean,
      color: tagColors[tags.length % tagColors.length],
      position: tags.fold(-1, (m, g) => g.position > m ? g.position : m) + 1,
      createdAt: now,
      updatedAt: now,
    );
    tags.add(tag);
    _save();
    return tag;
  }

  // ---------------------------------------------------------------- sous-tâches

  void addSubtask(Task t, String title) {
    if (title.trim().isEmpty) return;
    t.subtasks.add(
      Subtask(id: _uuid.v4(), title: title.trim(), updatedAt: nowMs()),
    );
    _save();
  }

  void toggleSubtask(Subtask s) {
    s.done = !s.done;
    s.updatedAt = nowMs();
    _save();
  }

  void deleteSubtask(Task t, Subtask s) {
    t.subtasks.remove(s);
    _tomb('subtask', s.id, t.id);
    _save();
  }

  void reorderSubtasks(Task t, int oldIndex, int newIndex) {
    t.subtasks.insert(newIndex, t.subtasks.removeAt(oldIndex));
    final now = nowMs();
    for (final s in t.subtasks) {
      s.updatedAt =
          now; // la position fait partie de la sous-tâche dans l'instantané
    }
    _save();
  }

  // ---------------------------------------------------------------- profils

  void setActiveProfile(String? id) {
    activeProfileId = id;
    _saveLocalOnly();
  }

  Profile createProfile(String name) {
    final now = nowMs();
    final p = Profile(
      id: _uuid.v4(),
      name: name.trim(),
      color: toHex(profileColors[profiles.length % profileColors.length]),
      position: profiles.isEmpty
          ? 0
          : profiles.map((p) => p.position).reduce((a, b) => a > b ? a : b) + 1,
      createdAt: now,
      updatedAt: now,
    );
    profiles.add(p);
    _save();
    return p;
  }

  void updateProfile(Profile p, String name, String color) {
    if (name.trim().isNotEmpty) p.name = name.trim();
    p.color = color;
    p.updatedAt = nowMs();
    _save();
  }

  /// Active (heure « HH:MM ») ou désactive ('') le report automatique. Le dernier
  /// passage est remis à maintenant : la nouvelle heure ne s'applique qu'à sa
  /// prochaine occurrence, changer le réglage ne déplace rien sur-le-champ.
  void setProfileAutoDefer(Profile p, String at) {
    final clock = at.trim().isEmpty ? '' : parseClock(at)?.text;
    if (clock == null) return;
    final now = nowMs();
    p.autoDeferAt = clock;
    p.updatedAt = now;
    _setAutoDeferStamps({..._autoDeferStamps(), p.id: now});
    _save();
  }

  Map<String, int> _autoDeferStamps() {
    try {
      final raw = _prefs.getString(_autoDeferKey);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, (v as num).toInt()),
      );
    } catch (_) {
      return {};
    }
  }

  void _setAutoDeferStamps(Map<String, int> stamps) =>
      _prefs.setString(_autoDeferKey, jsonEncode(stamps));

  /// Report automatique, porté de runAutoDefer() du desktop : chaque profil dont
  /// l'heure est passée depuis son dernier passage pousse ses tâches du jour
  /// non terminées au jour de reprise. Renvoie le nombre de tâches déplacées et
  /// le jour visé.
  ({int count, DateTime? day}) runAutoDefer([DateTime? at]) {
    final now = at ?? DateTime.now();
    final stamps = _autoDeferStamps();
    var stampsChanged = false;
    var moved = 0;
    DateTime? target;
    for (final p in profiles) {
      if (p.autoDeferAt.isEmpty) continue;
      final clock = parseClock(p.autoDeferAt);
      if (clock == null) continue;
      final last = stamps[p.id];
      stamps[p.id] = now.millisecondsSinceEpoch;
      stampsChanged = true;
      // Premier passage sur cet appareil : seules les heures à venir comptent.
      if (last == null) continue;
      final cutoff = lastCutoff(now, clock.hour, clock.minute);
      if (last >= cutoff.millisecondsSinceEpoch) continue;
      final moves = autoDeferMoves(tasks, p.id, cutoff);
      if (moves.isEmpty) continue;
      final ms = now.millisecondsSinceEpoch;
      for (final t in tasks) {
        final due = moves[t.id];
        if (due == null) continue;
        // Comme le desktop, le créneau se décale autant que l'échéance.
        if (t.plannedAt != null && t.dueAt != null) {
          t.plannedAt = t.plannedAt! + (due - t.dueAt!);
        }
        t.dueAt = due;
        if (t.startedAt != null) {
          t.timeSpent += (ms - t.startedAt!).clamp(0, 1 << 60);
          t.startedAt = null;
        }
        t.updatedAt = ms;
      }
      moved += moves.length;
      target = resumeDayFrom(cutoff);
    }
    if (stampsChanged) _setAutoDeferStamps(stamps);
    if (moved > 0) _save();
    return (count: moved, day: target);
  }

  /// Comme sur le desktop : les tâches du profil supprimé passent au profil suivant.
  bool deleteProfile(Profile p) {
    if (profiles.length <= 1) return false;
    final replacement = orderedProfiles.firstWhere((o) => o.id != p.id);
    final now = nowMs();
    var next =
        tasks
            .where((t) => t.profileId == replacement.id)
            .fold<int>(-1, (m, t) => t.position > m ? t.position : m) +
        1;
    final moved = tasks.where((t) => t.profileId == p.id).toList()
      ..sort(compareOpen);
    for (final t in moved) {
      t.profileId = replacement.id;
      t.position = next++;
      t.updatedAt = now;
    }
    profiles.remove(p);
    _tomb('profile', p.id);
    if (activeProfileId == p.id) activeProfileId = null;
    _save();
    return true;
  }

  // ---------------------------------------------------------------- réglages

  void saveSettings(Settings s) {
    settings = s;
    _saveLocalOnly();
  }
}
