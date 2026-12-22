import 'dart:convert';

/// Instantané `todo.json` (version 2) et fusion, portés de src/store_sync.go.
/// Les entités restent des Map afin de conserver à l'identique l'ordre des champs
/// (départage des égalités) et les champs inconnus, comme les images du desktop.

const snapshotVersion = 2;
const tombstoneRetentionMs = 180 * 24 * 3600 * 1000;

class Snapshot {
  List<Map<String, dynamic>> profiles,
      tags,
      tasks,
      subtasks,
      images,
      tombstones;
  Snapshot({
    List<Map<String, dynamic>>? profiles,
    List<Map<String, dynamic>>? tags,
    List<Map<String, dynamic>>? tasks,
    List<Map<String, dynamic>>? subtasks,
    List<Map<String, dynamic>>? images,
    List<Map<String, dynamic>>? tombstones,
  }) : profiles = profiles ?? [],
       tags = tags ?? [],
       tasks = tasks ?? [],
       subtasks = subtasks ?? [],
       images = images ?? [],
       tombstones = tombstones ?? [];

  static List<Map<String, dynamic>> _list(dynamic v) => ((v ?? []) as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  factory Snapshot.decode(String data) {
    if (data.trim().isEmpty) return Snapshot();
    final j = jsonDecode(data) as Map<String, dynamic>;
    final version = (j['version'] ?? 0) as int;
    if (version > snapshotVersion) {
      throw FormatException(
        'instantané créé par une version plus récente de Verk ($version)',
      );
    }
    return Snapshot(
      profiles: _list(j['profiles']),
      tags: _list(j['tags']),
      tasks: _list(j['tasks']),
      subtasks: _list(j['subtasks']),
      images: _list(j['images']),
      tombstones: _list(j['tombstones']),
    );
  }

  Map<String, dynamic> body() => {
    'version': snapshotVersion,
    'profiles': profiles,
    // Omis quand vide, comme le desktop.
    if (tags.isNotEmpty) 'tags': tags,
    'tasks': tasks,
    'subtasks': subtasks,
    'images': images,
    'tombstones': tombstones,
  };

  /// Même présentation que le desktop (indentation de 2 espaces + saut de ligne final).
  String encode() => '${const JsonEncoder.withIndent('  ').convert(body())}\n';

  bool sameAs(Snapshot o) => jsonEncode(body()) == jsonEncode(o.body());
}

int _i(Object? v) => (v as num?)?.toInt() ?? 0;

bool _remoteWins(Map l, Map r) {
  final la = _i(l['updatedAt']), ra = _i(r['updatedAt']);
  if (la != ra) return ra > la;
  return jsonEncode(r).compareTo(jsonEncode(l)) > 0;
}

Map<String, Map<String, dynamic>> _byId(List<Map<String, dynamic>> items) => {
  for (final i in items) i['id'] as String: i,
};

List<String> _union(Map a, Map b) =>
    {...a.keys, ...b.keys}.cast<String>().toList()..sort();

Map<String, dynamic> _pick(
  Map<String, Map<String, dynamic>> l,
  Map<String, Map<String, dynamic>> r,
  String id,
) {
  final a = l[id], b = r[id];
  if (a != null && b != null) return _remoteWins(a, b) ? b : a;
  return a ?? b!;
}

Map<String, Map<String, dynamic>> _mergeTombstones(
  List<Map<String, dynamic>> l,
  List<Map<String, dynamic>> r,
  int now,
) {
  final cutoff = now - tombstoneRetentionMs;
  final out = <String, Map<String, dynamic>>{};
  for (final t in [...l, ...r]) {
    final kind = t['kind'] as String? ?? '', id = t['id'] as String? ?? '';
    if (kind.isEmpty || id.isEmpty || _i(t['deletedAt']) < cutoff) continue;
    final key = '$kind\u0000$id';
    final existing = out[key];
    if (existing == null || _i(t['deletedAt']) > _i(existing['deletedAt'])) {
      out[key] = t;
    }
  }
  return out;
}

/// Ordre canonique des étiquettes, comme sortTags() du desktop.
int compareTags(Map a, Map b) {
  if (_i(a['position']) != _i(b['position'])) {
    return _i(a['position']).compareTo(_i(b['position']));
  }
  if (_i(a['createdAt']) != _i(b['createdAt'])) {
    return _i(a['createdAt']).compareTo(_i(b['createdAt']));
  }
  return (a['id'] as String).compareTo(b['id'] as String);
}

Snapshot mergeSnapshots(Snapshot local, Snapshot remote, int now) {
  final out = Snapshot();
  final tombs = _mergeTombstones(local.tombstones, remote.tombstones, now);
  Map<String, dynamic>? tomb(String kind, String id) => tombs['$kind\u0000$id'];

  // Une tâche reste vivante si un de ses enfants (ou une suppression d'enfant) est plus récent que sa suppression.
  final childActivity = <String, int>{};
  void bump(String? taskId, int at) {
    if (taskId == null || taskId.isEmpty) return;
    if (at > (childActivity[taskId] ?? 0)) childActivity[taskId] = at;
  }

  for (final s in [...local.subtasks, ...remote.subtasks]) {
    bump(s['taskId'] as String?, _i(s['updatedAt']));
  }
  for (final s in [...local.images, ...remote.images]) {
    bump(s['taskId'] as String?, _i(s['updatedAt']));
  }
  for (final t in tombs.values) {
    if (t['kind'] != 'task') bump(t['taskId'] as String?, _i(t['deletedAt']));
  }

  final lp = _byId(local.profiles), rp = _byId(remote.profiles);
  final survivingProfiles = <String>{};
  for (final id in _union(lp, rp)) {
    final win = _pick(lp, rp, id);
    final t = tomb('profile', id);
    if (t != null && _i(win['updatedAt']) <= _i(t['deletedAt'])) continue;
    out.profiles.add(win);
    survivingProfiles.add(id);
  }
  final lg = _byId(local.tags), rg = _byId(remote.tags);
  final survivingTags = <String>{};
  for (final id in _union(lg, rg)) {
    final win = _pick(lg, rg, id);
    final t = tomb('tag', id);
    if (t != null && _i(win['updatedAt']) <= _i(t['deletedAt'])) continue;
    out.tags.add(win);
    survivingTags.add(id);
  }
  out.tags.sort(compareTags);
  String fallback = '';
  int fallbackPos = 0;
  for (final p in out.profiles) {
    if (fallback.isEmpty || _i(p['position']) < fallbackPos) {
      fallback = p['id'] as String;
      fallbackPos = _i(p['position']);
    }
  }

  final lt = _byId(local.tasks), rt = _byId(remote.tasks);
  final surviving = <String>{};
  for (final id in _union(lt, rt)) {
    final win = Map<String, dynamic>.from(_pick(lt, rt, id));
    final t = tomb('task', id);
    if (t != null) {
      var alive = _i(win['updatedAt']);
      if ((childActivity[id] ?? 0) > alive) alive = childActivity[id]!;
      if (alive <= _i(t['deletedAt'])) continue;
    }
    if (!survivingProfiles.contains(win['profileId'])) {
      win['profileId'] = fallback;
    }
    // Une étiquette supprimée ailleurs quitte les tâches qui la portaient.
    final tags = win['tags'] as String? ?? '';
    if (tags.isNotEmpty) {
      final kept = tags.split(',').where(survivingTags.contains).join(',');
      if (kept.isEmpty) {
        win.remove('tags');
      } else {
        win['tags'] = kept;
      }
    }
    out.tasks.add(win);
    surviving.add(id);
  }

  void mergeChildren(
    String kind,
    List<Map<String, dynamic>> l,
    List<Map<String, dynamic>> r,
    List<Map<String, dynamic>> into,
  ) {
    final lm = _byId(l), rm = _byId(r);
    for (final id in _union(lm, rm)) {
      final win = _pick(lm, rm, id);
      if (!surviving.contains(win['taskId'])) continue;
      final t = tomb(kind, id);
      if (t != null && _i(win['updatedAt']) <= _i(t['deletedAt'])) continue;
      into.add(win);
    }
  }

  mergeChildren('subtask', local.subtasks, remote.subtasks, out.subtasks);
  mergeChildren('image', local.images, remote.images, out.images);
  out.tombstones = tombs.values.toList();

  int cmpStr(Object? a, Object? b) => (a as String).compareTo(b as String);
  out.profiles.sort((a, b) {
    if (_i(a['position']) != _i(b['position'])) {
      return _i(a['position']).compareTo(_i(b['position']));
    }
    if (_i(a['createdAt']) != _i(b['createdAt'])) {
      return _i(a['createdAt']).compareTo(_i(b['createdAt']));
    }
    return cmpStr(a['id'], b['id']);
  });
  out.tasks.sort((a, b) => cmpStr(a['id'], b['id']));
  out.subtasks.sort((a, b) {
    if (a['taskId'] != b['taskId']) return cmpStr(a['taskId'], b['taskId']);
    if (_i(a['position']) != _i(b['position'])) {
      return _i(a['position']).compareTo(_i(b['position']));
    }
    return cmpStr(a['id'], b['id']);
  });
  out.images.sort((a, b) {
    if (a['taskId'] != b['taskId']) return cmpStr(a['taskId'], b['taskId']);
    if (_i(a['createdAt']) != _i(b['createdAt'])) {
      return _i(a['createdAt']).compareTo(_i(b['createdAt']));
    }
    return cmpStr(a['id'], b['id']);
  });
  out.tombstones.sort((a, b) {
    if (a['kind'] != b['kind']) return cmpStr(a['kind'], b['kind']);
    return cmpStr(a['id'], b['id']);
  });
  return out;
}
