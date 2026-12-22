import 'models.dart';

const _day = Duration(days: 1);
const _weekdays = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];
const _weekdaysShort = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];
const _monthsShort = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

DateTime dt(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
int nowMs() => DateTime.now().millisecondsSinceEpoch;
DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String two(int n) => n.toString().padLeft(2, '0');

bool isOverdue(Task t, [int? now]) =>
    !t.done && t.dueAt != null && t.dueAt! < (now ?? nowMs());
bool isDueToday(Task t) =>
    !t.done && t.dueAt != null && isSameDay(dt(t.dueAt!), DateTime.now());
bool hasSpecificTime(int ms) {
  final d = dt(ms);
  return !(d.hour == 23 && d.minute == 59);
}

String formatTime(int ms) {
  final d = dt(ms);
  return '${two(d.hour)}:${two(d.minute)}';
}

String formatShortDate(int ms) {
  final d = dt(ms);
  final base = '${d.day} ${_monthsShort[d.month - 1]}';
  return d.year == DateTime.now().year ? base : '$base ${d.year}';
}

String formatLongDate(DateTime d) {
  final base = '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  return cap(d.year == DateTime.now().year ? base : '$base ${d.year}');
}

/// « Mar. 22 déc. », pour les champs étroits.
String formatMediumDate(DateTime d) =>
    '${_weekdaysShort[d.weekday - 1]}. ${formatShortDate(d.millisecondsSinceEpoch)}';

String dayKey(int ms) {
  final d = dt(ms);
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

String dayLabel(int ms) {
  final d = dt(ms);
  final today = startOfDay(DateTime.now());
  final day = startOfDay(d);
  if (day == today) return "Aujourd'hui";
  if (day == today.subtract(_day)) return 'Hier';
  return formatLongDate(d);
}

enum DueTone { danger, today, soon, later }

class DueMeta {
  final String label;
  final DueTone tone;
  const DueMeta(this.label, this.tone);
}

DueMeta? dueMeta(Task t) {
  if (t.dueAt == null) return null;
  final due = t.dueAt!;
  final now = nowMs();
  final time = hasSpecificTime(due) ? ' ${formatTime(due)}' : '';
  if (due < now && !t.done) return const DueMeta('En retard', DueTone.danger);
  final today = startOfDay(DateTime.now());
  final dueDay = startOfDay(dt(due));
  final diff = dueDay.difference(today).inDays;
  if (diff == 0) return DueMeta("Aujourd'hui$time", DueTone.today);
  if (diff == 1) return DueMeta('Demain$time', DueTone.soon);
  if (diff > 1 && diff <= 6) {
    return DueMeta(
      '${_weekdaysShort[dt(due).weekday - 1]} ${formatShortDate(due)}$time',
      DueTone.soon,
    );
  }
  return DueMeta('${formatShortDate(due)}$time', DueTone.later);
}

/// Jour de reprise à partir de [from] : lundi quand le week-end approche
/// (vendredi, samedi), le lendemain sinon.
DateTime resumeDayFrom(DateTime from) {
  final ahead = from.weekday == DateTime.friday
      ? 3
      : from.weekday == DateTime.saturday
      ? 2
      : 1;
  return DateTime(from.year, from.month, from.day + ahead);
}

/// Jour de reprise : lundi quand le week-end approche, demain sinon.
({DateTime date, String label}) resumeDay() {
  final now = DateTime.now();
  final weekend =
      now.weekday == DateTime.friday || now.weekday == DateTime.saturday;
  return (date: resumeDayFrom(now), label: weekend ? 'lundi' : 'demain');
}

/// Garde l'heure précise d'une échéance, sinon termine la journée à 23:59.
int resumeDueAtOn(int? dueAt, DateTime day) {
  if (dueAt != null && hasSpecificTime(dueAt)) {
    final o = dt(dueAt);
    return DateTime(
      day.year,
      day.month,
      day.day,
      o.hour,
      o.minute,
    ).millisecondsSinceEpoch;
  }
  return DateTime(day.year, day.month, day.day, 23, 59).millisecondsSinceEpoch;
}

int resumeDueAt(Task t) => resumeDueAtOn(t.dueAt, resumeDay().date);

/// Lit « H:MM » ou « HH:MM » ; renvoie null si l'heure est invalide.
({int hour, int minute, String text})? parseClock(String value) {
  final parts = value.trim().split(':');
  if (parts.length != 2 || parts[1].length != 2) return null;
  final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
    return null;
  }
  return (hour: h, minute: m, text: '${two(h)}:${two(m)}');
}

/// Dernière occurrence de [hour]:[minute] au plus tard à [now].
DateTime lastCutoff(DateTime now, int hour, int minute) {
  final cutoff = DateTime(now.year, now.month, now.day, hour, minute);
  return cutoff.isAfter(now)
      ? DateTime(now.year, now.month, now.day - 1, hour, minute)
      : cutoff;
}

/// Nouvelles échéances du report automatique, comme autoDeferMoves() sur le
/// desktop : tâches ouvertes du profil en retard, ou prévues le jour du report
/// sans heure précise ou à une heure qui ne dépasse pas celle du report. Une
/// tâche planifiée plus tard dans la soirée, ou sans échéance, reste en place.
Map<String, int> autoDeferMoves(
  Iterable<Task> tasks,
  String profileId,
  DateTime cutoff,
) {
  final moves = <String, int>{};
  final cutoffDay = startOfDay(cutoff);
  final target = resumeDayFrom(cutoff);
  for (final t in tasks) {
    if (t.done || t.profileId != profileId || t.dueAt == null) continue;
    final due = dt(t.dueAt!);
    final dueDay = startOfDay(due);
    final move =
        dueDay.isBefore(cutoffDay) ||
        (dueDay == cutoffDay &&
            (!hasSpecificTime(t.dueAt!) || !due.isAfter(cutoff)));
    if (move) moves[t.id] = resumeDueAtOn(t.dueAt, target);
  }
  return moves;
}

/// Nom du jour cible pour le toast : « aujourd’hui » (rattrapage du matin),
/// « demain » ou le jour de la semaine.
String deferDayLabel(DateTime day, DateTime now) {
  // Arrondi : un jour de changement d'heure dure 23 ou 25 h.
  final diff = (startOfDay(day).difference(startOfDay(now)).inHours / 24)
      .round();
  if (diff == 0) return 'aujourd’hui';
  if (diff == 1) return 'demain';
  return _weekdays[day.weekday - 1];
}

String createdAgo(int ms) {
  final d = dt(ms);
  if (isSameDay(d, DateTime.now())) return "aujourd'hui";
  final days = startOfDay(DateTime.now()).difference(startOfDay(d)).inDays;
  if (days == 1) return 'hier';
  if (days < 7) return 'il y a $days j';
  if (days < 30) return 'il y a ${days ~/ 7} sem.';
  return 'le ${formatShortDate(ms)}';
}

const defaultSlotMinutes = 60;

int slotMinutes(Task t) => t.duration > 0 ? t.duration : defaultSlotMinutes;

bool isPlannedToday(Task t) =>
    t.plannedAt != null && isSameDay(dt(t.plannedAt!), DateTime.now());

/// « 09:00 – 10:30 », précédé du jour quand le créneau n'est pas aujourd'hui.
String? formatSlot(Task t) {
  final at = t.plannedAt;
  if (at == null) return null;
  final range =
      '${formatTime(at)} – ${formatTime(at + slotMinutes(t) * 60000)}';
  if (isPlannedToday(t)) return range;
  final d = dt(at);
  final day = _weekdaysShort[d.weekday - 1].toLowerCase();
  return '$day. ${formatShortDate(at)} · $range';
}

int elapsedMs(Task t) =>
    t.timeSpent +
    (t.startedAt != null ? (nowMs() - t.startedAt!).clamp(0, 1 << 60) : 0);

String formatDuration(int ms) {
  final minutes = ms ~/ 60000;
  if (minutes < 1) return '< 1 min';
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60, r = minutes % 60;
  return r == 0 ? '$h h' : '$h h ${two(r)}';
}

int subtaskProgress(Task t) => t.subtasks.isEmpty
    ? 0
    : (t.subtasks.where((s) => s.done).length * 100 / t.subtasks.length)
          .round();

int compareOpen(Task a, Task b) {
  if (a.done != b.done) return a.done ? 1 : -1;
  if (a.done) return (b.completedAt ?? 0) - (a.completedAt ?? 0);
  if (a.position != b.position) return a.position.compareTo(b.position);
  if ((a.dueAt == null) != (b.dueAt == null)) return a.dueAt == null ? 1 : -1;
  if (a.dueAt != null && b.dueAt != null && a.dueAt != b.dueAt) {
    return a.dueAt!.compareTo(b.dueAt!);
  }
  return b.createdAt - a.createdAt;
}
