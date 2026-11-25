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
    final a = context.accent;
    final stats = store.stats;
    final done = store.completedTasks.length;
    final now = nowMs();

    final idle = store.idleTasks;
    final groups = <(String, List<Task>)>[];
    List<Task> filtered = const [];

    if (widget.todayMode) {
      final overdue = idle.where((t) => isOverdue(t, now)).toList();
      final today = idle
          .where((t) => !isOverdue(t, now) && isDueToday(t))
          .toList();
      final upcoming = idle
          .where(
            (t) =>
                t.dueAt != null &&
                !isOverdue(t, now) &&
                !isDueToday(t) &&
                t.dueAt! > now,
          )
          .toList();
      final undated = idle.where((t) => t.dueAt == null).toList();
      for (final g in [
        ('En retard', overdue),
        ("Aujourd'hui", today),
        ('À venir', upcoming),
        ('Sans date', undated),
      ]) {
        if (g.$2.isNotEmpty) groups.add(g);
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

    final subtitle = widget.todayMode
        ? (stats.open == 0
              ? 'Rien d’ouvert, la journée est à toi.'
              : '${stats.open} tâche${stats.open > 1 ? 's' : ''} ouverte${stats.open > 1 ? 's' : ''} dans ta liste.')
        : '${stats.open} ouverte${stats.open > 1 ? 's' : ''} · $done terminée${done > 1 ? 's' : ''}';

    Widget card(Task t, {Widget? handle}) => TaskCard(
      task: t,
      timeTracking: store.settings.timeTracking,
      dragHandle: handle,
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
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, _) => Material(
        color: Colors.transparent,
        child: Opacity(opacity: .92, child: child),
      ),
      itemCount: list.length,
      onReorderItem: (o, n) {
        final copy = [...list];
        copy.insert(n, copy.removeAt(o));
        store.reorder(copy);
      },
      itemBuilder: (_, i) => Padding(
        key: ValueKey(list[i].id),
        padding: const EdgeInsets.only(bottom: 9),
        child: ReorderableDelayedDragStartListener(
          index: i,
          child: card(list[i]),
        ),
      ),
    );

    Widget plain(List<Task> list) => Column(
      children: [
        for (final t in list)
          Padding(padding: const EdgeInsets.only(bottom: 9), child: card(t)),
      ],
    );

    final children = <Widget>[
      PageHead(
        eyebrow: [
          widget.todayMode ? formatLongDate(DateTime.now()) : 'Ma liste',
          if (store.activeProfile != null) store.activeProfile!.name,
        ].join(' · '),
        title: widget.todayMode ? "Aujourd'hui" : 'Toutes les tâches',
        subtitle: subtitle,
      ),
      const _ProfileBar(),
      _QuickAdd(
        controller: _quick,
        hint: widget.todayMode
            ? 'Ajouter une tâche pour aujourd’hui…'
            : 'Ajouter une tâche…',
        hintRight: widget.todayMode ? 'ce soir' : null,
        onSubmit: () => _add(store),
      ),
      if (!widget.todayMode)
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in const [
                (TaskFilter.all, 'Toutes'),
                (TaskFilter.overdue, 'En retard'),
                (TaskFilter.today, "Aujourd'hui"),
                (TaskFilter.undated, 'Sans date'),
              ])
                _Chip(
                  label: f.$2,
                  count: counts[f.$1]!,
                  active: _filter == f.$1,
                  onTap: () => setState(() => _filter = f.$1),
                ),
            ],
          ),
        ),
      if (store.startedTasks.isNotEmpty)
        _Group(
          'En cours',
          store.startedTasks.length,
          plain(store.startedTasks),
        ),
      if (widget.todayMode) ...[
        for (final g in groups) _Group(g.$1, g.$2.length, reorderable(g.$2)),
        if (store.doneToday.isNotEmpty)
          _Group(
            'Terminées aujourd’hui',
            store.doneToday.length,
            plain(store.doneToday),
          ),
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

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newTask,
        backgroundColor: a.color,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nouvelle tâche',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: SyncRefresh(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 96),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final String label;
  final int count;
  final Widget child;
  const _Group(this.label, this.count, this.child);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 17),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [GroupHead(label, count), child],
    ),
  );
}

class _Chip extends StatelessWidget {
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? a.soft : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? a.color.withValues(alpha: .16) : Tokens.line,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? a.strong : Tokens.muted,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 10.5,
                color: (active ? a.strong : Tokens.muted).withValues(alpha: .7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAdd extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? hintRight;
  final VoidCallback onSubmit;
  const _QuickAdd({
    required this.controller,
    required this.hint,
    this.hintRight,
    required this.onSubmit,
  });
  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Container(
      height: 50,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Tokens.line),
        boxShadow: Tokens.shadowSm,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: a.soft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(Icons.add_rounded, size: 19, color: a.strong),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: TextField(
              controller: controller,
              maxLength: 240,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSubmit(),
              style: const TextStyle(fontSize: 13.8),
              decoration: InputDecoration(
                counterText: '',
                hintText: hint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
                hintStyle: const TextStyle(
                  color: Tokens.muted2,
                  fontSize: 13.8,
                ),
              ),
            ),
          ),
          if (hintRight != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Tokens.surfaceSoft,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Tokens.line),
              ),
              child: Text(
                hintRight!,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: Tokens.muted2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Sélecteur de profil : « Tous » + un chip par profil.
class _ProfileBar extends StatelessWidget {
  const _ProfileBar();
  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    Widget chip(String label, bool active, VoidCallback onTap, {Color? dot}) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: active ? Tokens.text : Tokens.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: active ? Tokens.text : Tokens.line),
              ),
              child: Row(
                children: [
                  if (dot != null) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : Tokens.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    if (store.profiles.length < 2) return const SizedBox.shrink();
    return Container(
      height: 34,
      margin: const EdgeInsets.only(bottom: 14),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(
            'Tous',
            store.activeProfileId == null,
            () => store.setActiveProfile(null),
          ),
          for (final p in store.orderedProfiles)
            chip(
              p.name,
              store.activeProfileId == p.id,
              () => store.setActiveProfile(p.id),
              dot: p.colorValue,
            ),
        ],
      ),
    );
  }
}
