import 'package:flutter/material.dart';

import '../dates.dart';
import '../models.dart';
import '../theme.dart';
import 'common.dart';
import 'tags.dart';

/// Ligne de tâche plate, comme task-card sur le desktop.
class TaskCard extends StatelessWidget {
  final Task task;
  final List<Tag> tags;
  final bool timeTracking;
  final int imageCount;
  final VoidCallback onOpen, onToggle;

  /// Actions d'une tâche ouverte.
  final VoidCallback? onStart, onDefer, onDrop;

  /// Texte à droite de la ligne (heure de fin dans « Terminées »).
  final String? trailing;

  const TaskCard({
    super.key,
    required this.task,
    required this.onOpen,
    required this.onToggle,
    this.tags = const [],
    this.timeTracking = false,
    this.imageCount = 0,
    this.onStart,
    this.onDefer,
    this.onDrop,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final c = context.colors;
    final due = task.done ? null : dueMeta(task);
    final started = task.startedAt != null && !task.done;
    final slot = formatSlot(task);
    final doneSubs = task.subtasks.where((s) => s.done).length;
    final tracked = timeTracking ? elapsedMs(task) : 0;

    final meta = <Widget>[
      for (final tag in tags) TagPill(tag),
      if (slot != null) _meta(context, slot, color: c.textSoft),
      if (task.wontDo) _meta(context, 'Pas à faire'),
      if (due != null)
        _meta(
          context,
          due.label,
          icon: Icons.flag_outlined,
          color: switch (due.tone) {
            DueTone.danger => c.danger,
            DueTone.today => a.strong,
            _ => null,
          },
          bold: due.tone == DueTone.danger,
        ),
      if (timeTracking && (tracked > 0 || started))
        _meta(
          context,
          formatDuration(tracked),
          icon: Icons.play_arrow_rounded,
          color: started ? a.strong : null,
        ),
      if (task.subtasks.isNotEmpty)
        _meta(
          context,
          '$doneSubs/${task.subtasks.length}',
          icon: Icons.checklist_rounded,
        ),
      if (imageCount > 0)
        _meta(context, '$imageCount', icon: Icons.attach_file_rounded),
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(Tokens.radiusXs),
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              button: true,
              label: task.done ? 'Rouvrir la tâche' : 'Terminer la tâche',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 11, 12, 11),
                  child: TaskCheckbox(
                    checked: task.done,
                    wontDo: task.wontDo,
                    overdue: due?.tone == DueTone.danger,
                    dueToday: due?.tone == DueTone.today,
                    started: started,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: task.title,
                        children: [
                          if (started)
                            _inline(
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: a.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          if (task.description.isNotEmpty)
                            _inline(
                              Icon(
                                Icons.notes_rounded,
                                size: 14,
                                color: c.muted2,
                                semanticLabel: 'A une description',
                              ),
                            ),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.45,
                        color: task.done ? c.muted : c.text,
                        decoration: task.done
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: c.strike,
                      ),
                    ),
                    if (meta.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: meta,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 11),
                child: Text(
                  trailing!,
                  style: TextStyle(fontSize: 11.5, color: c.muted2),
                ),
              ),
            if (!task.done && onStart != null)
              IconButton(
                onPressed: onStart,
                tooltip: started ? 'Mettre en pause' : 'Commencer',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  started ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 18,
                  color: started ? a.strong : c.muted2,
                ),
              ),
            if (!task.done && (onDefer != null || onDrop != null))
              SizedBox(
                width: 32,
                height: 40,
                child: PopupMenuButton<VoidCallback>(
                  tooltip: 'Actions',
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 17,
                    color: c.muted2,
                  ),
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    if (onDefer != null)
                      _action(
                        context,
                        onDefer!,
                        Icons.wb_twilight_rounded,
                        'Reprendre ${resumeDay().label}',
                      ),
                    if (onDrop != null)
                      _action(
                        context,
                        onDrop!,
                        Icons.block_rounded,
                        'Ne pas faire',
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static WidgetSpan _inline(Widget child) => WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Padding(padding: const EdgeInsets.only(left: 7), child: child),
  );

  static PopupMenuItem<VoidCallback> _action(
    BuildContext context,
    VoidCallback value,
    IconData icon,
    String label,
  ) => PopupMenuItem(
    value: value,
    height: 40,
    child: Row(
      children: [
        Icon(icon, size: 17, color: context.colors.muted),
        const SizedBox(width: 10),
        Text(label),
      ],
    ),
  );

  Widget _meta(
    BuildContext context,
    String text, {
    IconData? icon,
    Color? color,
    bool bold = false,
  }) {
    final fg = color ?? context.colors.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              color: fg,
              fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}
