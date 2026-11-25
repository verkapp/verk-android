import 'package:flutter/material.dart';

import '../dates.dart';
import '../models.dart';
import '../theme.dart';
import 'common.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final bool timeTracking;
  final VoidCallback onOpen, onToggle, onStart, onDefer, onDrop;
  final Widget? dragHandle;

  const TaskCard({
    super.key,
    required this.task,
    required this.timeTracking,
    required this.onOpen,
    required this.onToggle,
    required this.onStart,
    required this.onDefer,
    required this.onDrop,
    this.dragHandle,
  });

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final due = task.done ? null : dueMeta(task);
    final started = task.startedAt != null && !task.done;
    final doneSubs = task.subtasks.where((s) => s.done).length;
    final tracked = timeTracking ? elapsedMs(task) : 0;

    final meta = <Widget>[
      _meta(Icons.schedule_rounded, 'Créée ${createdAgo(task.createdAt)}'),
      if (timeTracking && (tracked > 0 || started))
        _meta(
          Icons.play_arrow_rounded,
          formatDuration(tracked),
          color: started ? a.strong : null,
        ),
      if (task.subtasks.isNotEmpty) ...[
        _meta(Icons.checklist_rounded, '$doneSubs/${task.subtasks.length}'),
        _progress(a, subtaskProgress(task) / 100),
      ],
    ];

    return Material(
      color: task.done ? Tokens.surfaceSoft : Tokens.surface,
      borderRadius: BorderRadius.circular(Tokens.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(Tokens.radius),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 6, 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Tokens.radius),
            border: Border.all(color: started ? a.ring : Tokens.line),
            boxShadow: task.done ? null : Tokens.shadowSm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (dragHandle != null) ...[
                dragHandle!,
                const SizedBox(width: 6),
              ],
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: _Checkbox(
                  checked: task.done,
                  wontDo: task.wontDo,
                  onTap: onToggle,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          task.title,
                          style: TextStyle(
                            fontSize: 14.8,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            color: task.done ? Tokens.muted : Tokens.text,
                            decoration: task.done
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: const Color(0xFFCBC6BF),
                            decorationThickness: 1,
                          ),
                        ),
                        if (task.wontDo)
                          const Pill(
                            'Pas à faire',
                            bg: Tokens.surfaceMuted,
                            fg: Tokens.muted,
                          ),
                        if (due != null) _duePill(a, due),
                      ],
                    ),
                    if (task.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        task.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.8,
                          height: 1.45,
                          color: Tokens.muted,
                        ),
                      ),
                    ],
                    SizedBox(height: task.done ? 5 : 9),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: meta,
                    ),
                  ],
                ),
              ),
              if (!task.done) ...[
                _IconAction(
                  icon: Icons.block_rounded,
                  tooltip: 'Ne pas faire',
                  onTap: onDrop,
                ),
                _IconAction(
                  icon: Icons.wb_twilight_rounded,
                  tooltip: 'Reprendre ${resumeDay().label}',
                  onTap: onDefer,
                ),
                _IconAction(
                  icon: started
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  tooltip: started ? 'Mettre en pause' : 'Commencer',
                  color: started ? a.color : null,
                  onTap: onStart,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _duePill(Accent a, DueMeta due) {
    final (bg, fg) = switch (due.tone) {
      DueTone.danger => (Tokens.dangerSoft, Tokens.danger),
      DueTone.today => (a.soft, a.strong),
      DueTone.soon => (Tokens.surfaceMuted, Tokens.textSoft),
      DueTone.later => (Tokens.surfaceSoft, Tokens.muted),
    };
    return Pill(due.label, bg: bg, fg: fg);
  }

  Widget _meta(IconData icon, String text, {Color? color}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: color ?? Tokens.muted2),
      const SizedBox(width: 5),
      Text(
        text,
        style: TextStyle(fontSize: 11.5, color: color ?? Tokens.muted2),
      ),
    ],
  );

  Widget _progress(Accent a, double v) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: SizedBox(
      width: 44,
      height: 3,
      child: Stack(
        children: [
          const ColoredBox(
            color: Tokens.surfaceMuted,
            child: SizedBox.expand(),
          ),
          FractionallySizedBox(
            widthFactor: v.clamp(0, 1),
            child: ColoredBox(
              color: a.color.withValues(alpha: .65),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Checkbox extends StatelessWidget {
  final bool checked, wontDo;
  final VoidCallback onTap;
  const _Checkbox({
    required this.checked,
    required this.onTap,
    this.wontDo = false,
  });
  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 21,
          height: 21,
          decoration: BoxDecoration(
            color: wontDo
                ? Tokens.surfaceMuted
                : checked
                ? a.color
                : Tokens.surface,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: wontDo
                  ? Tokens.lineStrong
                  : checked
                  ? a.color
                  : Tokens.checkBorder,
              width: 1.5,
            ),
          ),
          child: wontDo
              ? const Icon(Icons.close_rounded, size: 14, color: Tokens.muted)
              : checked
              ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color? color;
  final VoidCallback onTap;
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: tooltip,
    icon: Icon(icon, size: 19, color: color ?? Tokens.muted2),
    constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
  );
}
