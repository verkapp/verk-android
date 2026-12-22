import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/sync_refresh.dart';
import '../widgets/task_card.dart';
import 'task_editor.dart';

class TaskListScreen extends StatefulWidget {
  final bool todayMode;
  const TaskListScreen({super.key, required this.todayMode});
  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  final _quick = TextEditingController();
  TaskFilter _filter = TaskFilter.all;

  @override
  void dispose() {
    _quick.dispose();
    super.dispose();
  }

  void _add(TodoStore store) {
    final title = _quick.text.trim();
    if (title.isEmpty) return;
    // Vue « Aujourd'hui » : échéance ce soir, comme sur le bureau.
    final due = widget.todayMode
        ? DateTime.now()
              .copyWith(
                hour: 23,
                minute: 59,
                second: 0,
                millisecond: 0,
                microsecond: 0,
              )
              .millisecondsSinceEpoch
        : null;
    store.createTask(title, dueAt: due);
    _quick.clear();
  }

  Future<void> _newTask() async {
    final created = await openTaskEditor(
      context,
      initialTitle: _quick.text.trim(),
    );
    if (created == true && mounted) _quick.clear();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final c = context.colors;
    final stats = store.stats;
    final done = store.completedTasks.length;
    final now = nowMs();

    final idle = store.idleTasks;
    final groups = <(String, String, List<Task>)>[];
    List<Task> filtered = const [];

    if (widget.todayMode) {
      final overdue = idle.where((t) => isOverdue(t, now)).toList();
      // Un créneau posé aujourd'hui range la tâche dans la journée, quelle que
      // soit son échéance (comme sur le desktop).
      final today = idle
          .where(
            (t) => !isOverdue(t, now) && (isDueToday(t) || isPlannedToday(t)),
          )
          .toList();
      final upcoming = idle
          .where(
            (t) =>
                t.dueAt != null &&
                !isOverdue(t, now) &&
                !isDueToday(t) &&
                !isPlannedToday(t) &&
                t.dueAt! > now,
          )
          .toList();
      final undated = idle
          .where((t) => t.dueAt == null && !isPlannedToday(t))
          .toList();
      for (final g in [
        ('overdue', 'En retard', overdue),
        ('today', "Aujourd'hui", today),
        ('upcoming', 'À venir', upcoming),
        ('undated', 'Sans date', undated),
      ]) {
        if (g.$3.isNotEmpty) groups.add(g);
      }
    } else {
      filtered = switch (_filter) {
        TaskFilter.overdue => idle.where((t) => isOverdue(t, now)).toList(),
        TaskFilter.today =>
          idle.where((t) => isDueToday(t) && !isOverdue(t, now)).toList(),
        TaskFilter.undated => idle.where((t) => t.dueAt == null).toList(),
        TaskFilter.all => idle,
      };
    }

    final open = store.openTasks;
    final counts = {
      TaskFilter.all: open.length,
      TaskFilter.overdue: open.where((t) => isOverdue(t, now)).length,
      TaskFilter.today: open
          .where((t) => isDueToday(t) && !isOverdue(t, now))
          .length,
      TaskFilter.undated: open.where((t) => t.dueAt == null).length,
    };

    final openLabel = stats.open == 0
        ? 'rien d’ouvert'
        : '${stats.open} ouverte${stats.open > 1 ? 's' : ''}';
    final planned = open
        .where(isPlannedToday)
        .fold<int>(0, (sum, t) => sum + slotMinutes(t));
    final subtitle = widget.todayMode
        ? [
            formatLongDate(DateTime.now()),
            openLabel,
            if (planned > 0)
              '${formatDuration(planned * 60000)} planifiée${planned >= 120 ? 's' : ''}',
          ].join(' · ')
        : '$openLabel · $done terminée${done > 1 ? 's' : ''}';

    final images = <Object?, int>{};
    for (final image in store.images) {
      images.update(image['taskId'], (n) => n + 1, ifAbsent: () => 1);
    }

    Widget card(Task t) => TaskCard(
      task: t,
      tags: store.tagsOf(t),
      imageCount: images[t.id] ?? 0,
      timeTracking: store.settings.timeTracking,
      onOpen: () => openTaskEditor(context, task: t),
      onToggle: () => store.setDone(t, !t.done),
      onStart: () => store.toggleStarted(t),
      onDefer: () => _toast('Reprise ${store.defer(t)}'),
      onDrop: () {
        store.setWontDo(t);
        _toast('Tâche classée comme pas à faire.');
      },
    );

    Widget reorderable(List<Task> list) => ReorderableListView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, _) => Material(
        color: c.surfaceSoft,
        borderRadius: BorderRadius.circular(Tokens.radiusXs),
        child: child,
      ),
      itemCount: list.length,
      onReorderItem: (o, n) {
        final copy = [...list];
        copy.insert(n, copy.removeAt(o));
        store.reorder(copy);
      },
      itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
        key: ValueKey(list[i].id),
        index: i,
        child: card(list[i]),
      ),
    );

    Widget plain(List<Task> list) =>
        Column(children: [for (final t in list) card(t)]);

    final collapsed = store.collapsedSections;
    Widget group(
      String key,
      String label,
      List<Task> list,
      Widget Function(List<Task>) rows,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        children: [
          GroupHead(
            label,
            list.length,
            danger: key == 'overdue',
            collapsed: collapsed.contains(key),
            onToggle: () => store.toggleSection(key),
          ),
          if (!collapsed.contains(key)) ...[
            const SizedBox(height: 2),
            rows(list),
          ],
        ],
      ),
    );

    final children = <Widget>[
      _QuickAdd(
        controller: _quick,
        hint: widget.todayMode
            ? 'Ajouter une tâche pour aujourd’hui'
            : 'Ajouter une tâche',
        onSubmit: () => _add(store),
      ),
      if (!widget.todayMode)
        _Segmented(
          value: _filter,
          counts: counts,
          onChanged: (f) => setState(() => _filter = f),
        ),
      if (store.startedTasks.isNotEmpty)
        group('in-progress', 'En cours', store.startedTasks, plain),
      if (widget.todayMode) ...[
        for (final g in groups) group(g.$1, g.$2, g.$3, reorderable),
        if (store.doneToday.isNotEmpty)
          group('done-today', 'Terminées aujourd’hui', store.doneToday, plain),
        if (groups.isEmpty && store.startedTasks.isEmpty)
          EmptyState(
            title: store.openTasks.isEmpty ? 'Tout est calme' : 'Rien ici',
            text: store.openTasks.isEmpty
                ? 'Rien d’ouvert pour l’instant. Ajoute une tâche, ou savoure le silence.'
                : 'Cette vue est vide, mais ta liste contient encore des choses.',
          ),
      ] else if (filtered.isNotEmpty)
        reorderable(filtered)
      else if (store.startedTasks.isEmpty)
        EmptyState(
          title: switch (_filter) {
            TaskFilter.overdue => 'Rien en retard',
            TaskFilter.today => 'Rien pour aujourd’hui',
            TaskFilter.undated => 'Aucune tâche sans date',
            TaskFilter.all => 'Ta liste est vide',
          },
          text: _filter == TaskFilter.all
              ? 'Ajoute ta première tâche ci-dessus, une seule suffit pour démarrer.'
              : 'Aucune tâche ne correspond à ce filtre pour le moment.',
        ),
    ];

    return Panel(
      header: PageHead(
        title: widget.todayMode ? "Aujourd'hui" : 'Toutes les tâches',
        subtitle: subtitle,
        actions: const [ProfileMenu()],
      ),
      fab: AddFab(onPressed: _newTask),
      body: SyncRefresh(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 88),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: children,
        ),
      ),
    );
  }
}

/// Filtres en contrôle segmenté.
class _Segmented extends StatelessWidget {
  final TaskFilter value;
  final Map<TaskFilter, int> counts;
  final ValueChanged<TaskFilter> onChanged;
  const _Segmented({
    required this.value,
    required this.counts,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.surfaceMuted,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          for (final f in const [
            (TaskFilter.all, 'Toutes'),
            (TaskFilter.overdue, 'En retard'),
            (TaskFilter.today, "Aujourd'hui"),
            (TaskFilter.undated, 'Sans date'),
          ])
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(f.$1),
                child: Container(
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == f.$1 ? c.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${f.$2} ${counts[f.$1]}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: value == f.$1 ? c.text : c.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ajout rapide : une ligne de tâche vide, case en pointillés.
class _QuickAdd extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final VoidCallback onSubmit;
  const _QuickAdd({
    required this.controller,
    required this.hint,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 44,
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const SizedBox(width: 2),
          CustomPaint(
            size: const Size.square(18),
            painter: BoxBorderPainter(c.muted2, dashed: true),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              maxLength: 240,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSubmit(),
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                counterText: '',
                hintText: hint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
