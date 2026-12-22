import 'dart:convert';
import 'dart:io';

import 'snapshot.dart';

/// Format 3 du dépôt de synchronisation, porté de src/sync_layout.go (Verk 3.0) :
/// un dossier par profil et un fichier JSON par tâche, pour qu'un commit ne touche
/// que les tâches modifiées.
///
///     profiles/<id du profil>/profile.json
///     profiles/<id du profil>/tasks/<id>.json   la tâche, ses sous-tâches et ses images
///     tombstones.json                           suppressions, gardées six mois
///     tags.json                                 étiquettes, communes aux profils
///     images/                                   pièces jointes (inchangé)
///     todo.json                                 barrière pour les versions 2.0 et antérieures
///
/// Les fichiers sont écrits octet pour octet comme le desktop (ordre des champs,
/// indentation, échappement de Go) : sinon chaque appareil réécrirait les fichiers
/// de l'autre à chaque synchronisation.
const syncFormatVersion = 3;
const _profilesDir = 'profiles';
const _profileFile = 'profile.json';
const _tasksDir = 'tasks';
const _tombstonesFile = 'tombstones.json';
const _tagsFile = 'tags.json';
const legacySnapshotFile = 'todo.json';

const migrationCommitMessage =
    'sync: migration vers un fichier par tâche (format 3)';

/// Contenu de la barrière, identique à newLayoutFence() du desktop.
const _fence = {
  'version': syncFormatVersion,
  'layout': 'profiles/<profil>/tasks/<tâche>.json',
  'note': 'Les tâches sont rangées dans profiles/. Mets Verk à jour sur cet appareil pour synchroniser.',
};

/// Ce que contient un dépôt : les données, et s'il restait un `todo.json` au
/// format 2 à migrer.
class RepoSnapshot {
  final Snapshot snapshot;
  final bool legacy;
  const RepoSnapshot(this.snapshot, this.legacy);
}

String _sep = Platform.pathSeparator;
String _join(List<String> parts) => parts.join(_sep);

/// Lit les données d'un dépôt, quel que soit son format. Un `todo.json` au
/// format 2 est fusionné avec l'arborescence quand les deux existent : un ancien
/// appareil a pu pousser une dernière fois avant de rencontrer la barrière.
RepoSnapshot readRepoSnapshot(String dir, int now) {
  final tree = readSnapshotTree(dir);
  final legacyFile = File(_join([dir, legacySnapshotFile]));
  if (!legacyFile.existsSync()) return RepoSnapshot(tree, false);
  final data = legacyFile.readAsStringSync();
  var version = 0;
  if (data.trim().isNotEmpty) {
    final header = jsonDecode(data);
    if (header is! Map) {
      throw const FormatException('instantané de synchronisation illisible');
    }
    version = (header['version'] as num?)?.toInt() ?? 0;
  }
  if (version > syncFormatVersion) {
    throw FormatException(
      'instantané de synchronisation créé par une version plus récente de Verk ($version)',
    );
  }
  if (version == syncFormatVersion) return RepoSnapshot(tree, false);
  final legacy = Snapshot.decode(data);
  return RepoSnapshot(mergeSnapshots(tree, legacy, now), true);
}

List<Map<String, dynamic>> _maps(Object? v) => ((v ?? []) as List)
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

/// Lit profiles/, tags.json et tombstones.json. Un dossier absent vaut des données vides.
Snapshot readSnapshotTree(String dir) {
  final out = Snapshot();
  final tombs = File(_join([dir, _tombstonesFile]));
  if (tombs.existsSync()) {
    final j = jsonDecode(tombs.readAsStringSync()) as Map<String, dynamic>;
    out.tombstones.addAll(_maps(j['tombstones']));
  }
  final tags = File(_join([dir, _tagsFile]));
  if (tags.existsSync()) {
    final j = jsonDecode(tags.readAsStringSync()) as Map<String, dynamic>;
    out.tags.addAll(_maps(j['tags']));
  }
  final root = Directory(_join([dir, _profilesDir]));
  if (!root.existsSync()) return _sorted(out);

  for (final profileDir in root.listSync().whereType<Directory>()) {
    final profile = File(_join([profileDir.path, _profileFile]));
    if (profile.existsSync()) {
      out.profiles.add(
        Map<String, dynamic>.from(jsonDecode(profile.readAsStringSync())),
      );
    }
    final tasks = Directory(_join([profileDir.path, _tasksDir]));
    if (!tasks.existsSync()) continue;
    for (final f in tasks.listSync().whereType<File>()) {
      if (!f.path.endsWith('.json')) continue;
      final j = Map<String, dynamic>.from(jsonDecode(f.readAsStringSync()));
      final subs = _maps(j.remove('subtasks'));
      final images = _maps(j.remove('images'));
      final taskId = j['id'] as String;
      out.tasks.add(j);
      for (final s in subs) {
        out.subtasks.add({
          'id': s['id'],
          'taskId': taskId,
          'title': s['title'],
          'done': s['done'],
          'position': s['position'],
          'updatedAt': s['updatedAt'],
        });
      }
      for (final i in images) {
        out.images.add({
          'id': i['id'],
          'taskId': taskId,
          'name': i['name'],
          'file': i['file'],
          'createdAt': i['createdAt'],
          'updatedAt': i['updatedAt'],
        });
      }
    }
  }
  return _sorted(out);
}

int _i(Object? v) => (v as num?)?.toInt() ?? 0;
int _s(Object? a, Object? b) => (a as String).compareTo(b as String);

/// Ordre canonique de sortSnapshot() côté desktop.
Snapshot _sorted(Snapshot s) {
  s.profiles.sort((a, b) {
    if (_i(a['position']) != _i(b['position'])) {
      return _i(a['position']).compareTo(_i(b['position']));
    }
    if (_i(a['createdAt']) != _i(b['createdAt'])) {
      return _i(a['createdAt']).compareTo(_i(b['createdAt']));
    }
    return _s(a['id'], b['id']);
  });
  s.tags.sort(compareTags);
  s.tasks.sort((a, b) => _s(a['id'], b['id']));
  s.subtasks.sort((a, b) {
    if (a['taskId'] != b['taskId']) return _s(a['taskId'], b['taskId']);
    if (_i(a['position']) != _i(b['position'])) {
      return _i(a['position']).compareTo(_i(b['position']));
    }
    return _s(a['id'], b['id']);
  });
  s.images.sort((a, b) {
    if (a['taskId'] != b['taskId']) return _s(a['taskId'], b['taskId']);
    if (_i(a['createdAt']) != _i(b['createdAt'])) {
      return _i(a['createdAt']).compareTo(_i(b['createdAt']));
    }
    return _s(a['id'], b['id']);
  });
  s.tombstones.sort((a, b) {
    if (a['kind'] != b['kind']) return _s(a['kind'], b['kind']);
    return _s(a['id'], b['id']);
  });
  return s;
}

// Champs dans l'ordre des structs Go ; les champs `omitempty` sont omis quand vides.
Map<String, dynamic> _profile(Map p) => {
  'id': p['id'],
  'name': p['name'] ?? '',
  'color': p['color'] ?? '',
  'position': _i(p['position']),
  'createdAt': _i(p['createdAt']),
  'updatedAt': _i(p['updatedAt']),
  if ((p['autoDeferAt'] ?? '') != '') 'autoDeferAt': p['autoDeferAt'],
};

Map<String, dynamic> _tag(Map t) => {
  'id': t['id'],
  'name': t['name'] ?? '',
  'color': t['color'] ?? '',
  'position': _i(t['position']),
  'createdAt': _i(t['createdAt']),
  'updatedAt': _i(t['updatedAt']),
};

Map<String, dynamic> _task(Map t) => {
  'id': t['id'],
  'profileId': t['profileId'] ?? '',
  'title': t['title'] ?? '',
  'description': t['description'] ?? '',
  'done': t['done'] ?? false,
  if (t['wontDo'] == true) 'wontDo': true,
  'position': _i(t['position']),
  'createdAt': _i(t['createdAt']),
  'dueAt': (t['dueAt'] as num?)?.toInt(),
  if (t['plannedAt'] != null) 'plannedAt': _i(t['plannedAt']),
  if (_i(t['duration']) != 0) 'duration': _i(t['duration']),
  if ((t['tags'] ?? '') != '') 'tags': t['tags'],
  'completedAt': (t['completedAt'] as num?)?.toInt(),
  'startedAt': (t['startedAt'] as num?)?.toInt(),
  'timeSpent': _i(t['timeSpent']),
  'updatedAt': _i(t['updatedAt']),
};

Map<String, dynamic> _tombstone(Map t) => {
  'kind': t['kind'] ?? '',
  'id': t['id'] ?? '',
  if ((t['taskId'] ?? '') != '') 'taskId': t['taskId'],
  'deletedAt': _i(t['deletedAt']),
};

/// JSON indenté comme json.MarshalIndent de Go : `<`, `>`, `&`, U+2028 et U+2029
/// sont échappés. Ces caractères n'apparaissent que dans les chaînes, le
/// remplacement ne touche donc pas la structure.
String goJson(Object? value) {
  final text = const JsonEncoder.withIndent('  ').convert(value);
  final b = StringBuffer();
  for (final r in text.runes) {
    switch (r) {
      case 0x3c:
        b.write('\\u003c');
      case 0x3e:
        b.write('\\u003e');
      case 0x26:
        b.write('\\u0026');
      case 0x2028:
        b.write('\\u2028');
      case 0x2029:
        b.write('\\u2029');
      default:
        b.writeCharCode(r);
    }
  }
  b.write('\n');
  return b.toString();
}

/// Garde un identifiant utilisable comme nom de fichier sur toutes les plateformes.
String safeName(String id) {
  if (id.isEmpty) return '_';
  return id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
}

/// Écrit les données dans l'arborescence et la barrière. Les fichiers inchangés
/// ne sont pas réécrits ; ceux des tâches ou profils disparus sont supprimés.
void writeSnapshotTree(String dir, Snapshot snap) {
  final s = _sorted(
    Snapshot(
      profiles: [...snap.profiles],
      tags: [...snap.tags],
      tasks: [...snap.tasks],
      subtasks: [...snap.subtasks],
      images: [...snap.images],
      tombstones: [...snap.tombstones],
    ),
  );
  final want = <String, String>{};
  void add(List<String> rel, Object value) =>
      want[_join([dir, ...rel])] = goJson(value);

  add([legacySnapshotFile], _fence);
  add([_tombstonesFile], {'tombstones': s.tombstones.map(_tombstone).toList()});
  // Comme le desktop : tags.json n'existe que s'il y a au moins une étiquette.
  if (s.tags.isNotEmpty) {
    add([_tagsFile], {'tags': s.tags.map(_tag).toList()});
  } else {
    final stale = File(_join([dir, _tagsFile]));
    if (stale.existsSync()) stale.deleteSync();
  }
  for (final p in s.profiles) {
    add([_profilesDir, safeName(p['id'] as String), _profileFile], _profile(p));
  }

  final subs = <String, List<Map<String, dynamic>>>{};
  for (final sub in s.subtasks) {
    subs.putIfAbsent(sub['taskId'] as String, () => []).add({
      'id': sub['id'],
      'title': sub['title'] ?? '',
      'done': sub['done'] ?? false,
      'position': _i(sub['position']),
      'updatedAt': _i(sub['updatedAt']),
    });
  }
  final images = <String, List<Map<String, dynamic>>>{};
  for (final img in s.images) {
    images.putIfAbsent(img['taskId'] as String, () => []).add({
      'id': img['id'],
      'name': img['name'] ?? '',
      'file': img['file'] ?? '',
      'createdAt': _i(img['createdAt']),
      'updatedAt': _i(img['updatedAt']),
    });
  }
  for (final t in s.tasks) {
    final id = t['id'] as String;
    add(
      [
        _profilesDir,
        safeName((t['profileId'] ?? '') as String),
        _tasksDir,
        '${safeName(id)}.json',
      ],
      {..._task(t), 'subtasks': subs[id] ?? [], 'images': images[id] ?? []},
    );
  }

  for (final e in want.entries) {
    _writeIfChanged(e.key, e.value);
  }
  _removeStale(_join([dir, _profilesDir]), want.keys.toSet());
}

void _writeIfChanged(String path, String data) {
  final f = File(path);
  if (f.existsSync() && f.readAsStringSync() == data) return;
  f.parent.createSync(recursive: true);
  final tmp = File('$path.tmp');
  tmp.writeAsStringSync(data);
  tmp.renameSync(path);
}

/// Supprime les fichiers JSON de profiles/ que les données ne produisent plus,
/// puis les dossiers vidés, les plus profonds d'abord.
void _removeStale(String root, Set<String> keep) {
  final rootDir = Directory(root);
  if (!rootDir.existsSync()) return;
  final dirs = <Directory>[];
  for (final e in rootDir.listSync(recursive: true)) {
    if (e is Directory) {
      dirs.add(e);
    } else if (e is File &&
        e.path.endsWith('.json') &&
        !keep.contains(e.path)) {
      e.deleteSync();
    }
  }
  dirs.sort((a, b) => b.path.length.compareTo(a.path.length));
  for (final d in dirs) {
    if (d.existsSync() && d.listSync().isEmpty) d.deleteSync();
  }
}
