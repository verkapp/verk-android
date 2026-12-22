import 'package:flutter/painting.dart';

/// Les modèles reprennent les champs de l'instantané `todo.json` du desktop
/// (src/store_sync.go) pour que la synchronisation git soit compatible.

class Subtask {
  String id;
  String title;
  bool done;
  int updatedAt;
  Subtask({
    required this.id,
    required this.title,
    this.done = false,
    required this.updatedAt,
  });
}

class Profile {
  String id;
  String name;
  String color; // "#rrggbb"
  int position;
  int createdAt;
  int updatedAt;

  /// Heure « HH:MM » du report automatique des tâches du jour non terminées ; vide = désactivé.
  String autoDeferAt;
  Profile({
    required this.id,
    required this.name,
    required this.color,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
    this.autoDeferAt = '',
  });

  Color get colorValue => parseHex(color);
}

Color parseHex(String hex) {
  final h = hex.replaceFirst('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return Color(v ?? 0xFF7B6CF0);
}

String toHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Étiquette partagée entre tous les profils (`tags.json` du dépôt).
class Tag {
  String id;
  String name;
  String color; // "#rrggbb"
  int position;
  int createdAt;
  int updatedAt;
  Tag({
    required this.id,
    required this.name,
    required this.color,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
  });

  Color get colorValue => parseHex(color);
}

class Task {
  String id;
  String profileId;
  String title;
  String description;
  bool done;

  /// Tâche fermée (done = true) sans avoir été faite : « pas à faire ».
  bool wontDo;
  int position;
  int createdAt;
  int? dueAt;

  /// Début du créneau planifié sur le desktop (ms), null si non planifiée.
  int? plannedAt;

  /// Durée du créneau en minutes ; 0 = durée par défaut (60).
  int duration;

  /// Identifiants d'étiquettes, dans l'ordre choisi.
  List<String> tags;
  int? completedAt;
  int? startedAt;
  int timeSpent;
  int updatedAt;
  List<Subtask> subtasks;

  Task({
    required this.id,
    required this.profileId,
    required this.title,
    this.description = '',
    this.done = false,
    this.wontDo = false,
    this.position = 0,
    required this.createdAt,
    this.dueAt,
    this.plannedAt,
    this.duration = 0,
    List<String>? tags,
    this.completedAt,
    this.startedAt,
    this.timeSpent = 0,
    required this.updatedAt,
    List<Subtask>? subtasks,
  }) : subtasks = subtasks ?? [],
       tags = tags ?? [];
}

class Tombstone {
  final String kind; // profile | tag | task | subtask | image
  final String id;
  final String taskId;
  final int deletedAt;
  const Tombstone(this.kind, this.id, this.taskId, this.deletedAt);
}

class Settings {
  /// Accent pastel, ou « theme » pour celui du thème de couleurs.
  String accent;
  bool timeTracking;
  bool showMomentum;

  /// « system », « light » ou « dark ».
  String themeMode;
  String lightTheme;
  String darkTheme;
  Settings({
    this.accent = 'lavande',
    this.themeMode = 'system',
    this.lightTheme = 'verk-light',
    this.darkTheme = 'verk-dark',
    this.timeTracking = false,
    this.showMomentum = true,
  });

  Map<String, dynamic> toJson() => {
    'accent': accent,
    'themeMode': themeMode,
    'lightTheme': lightTheme,
    'darkTheme': darkTheme,
    'timeTracking': timeTracking,
    'showMomentum': showMomentum,
  };
  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
    accent: j['accent'] ?? 'lavande',
    themeMode: j['themeMode'] ?? 'system',
    lightTheme: j['lightTheme'] ?? 'verk-light',
    darkTheme: j['darkTheme'] ?? 'verk-dark',
    timeTracking: j['timeTracking'] ?? false,
    showMomentum: j['showMomentum'] ?? true,
  );
}

/// Configuration de la synchronisation : propre à chaque appareil, jamais synchronisée.
class SyncConfig {
  String remote;
  String user;
  String token;
  String branch;
  bool enabled;
  int lastAt;
  String lastError;
  SyncConfig({
    this.remote = '',
    this.user = 'git',
    this.token = '',
    this.branch = 'main',
    this.enabled = true,
    this.lastAt = 0,
    this.lastError = '',
  });

  bool get configured => remote.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'remote': remote,
    'user': user,
    'token': token,
    'branch': branch,
    'enabled': enabled,
    'lastAt': lastAt,
    'lastError': lastError,
  };
  factory SyncConfig.fromJson(Map<String, dynamic> j) => SyncConfig(
    remote: j['remote'] ?? '',
    user: j['user'] ?? 'git',
    token: j['token'] ?? '',
    branch: j['branch'] ?? 'main',
    enabled: j['enabled'] ?? true,
    lastAt: j['lastAt'] ?? 0,
    lastError: j['lastError'] ?? '',
  );
}
