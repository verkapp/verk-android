import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/sync_refresh.dart';
import 'task_editor.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final a = context.accent;
    final groups = store.history;
    final completed = store.completedTasks;
    final total = completed.length;
    final dropped = store.doneTasks.length - total;
    final weekAgo = nowMs() - 7 * 86400000;
    final week = completed.where((t) => t.completedAt! >= weekAgo).length;

    return Scaffold(
      body: SafeArea(
        child: SyncRefresh(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            children: [
              PageHead(
                eyebrow: 'Journal',
                title: 'Historique',
                subtitle:
                    '$total tâche${total > 1 ? 's terminées' : ' terminée'}'
                    '${week > 0 && week < total ? ' · $week ces 7 derniers jours' : ''}'
                    '${dropped > 0 ? ' · $dropped pas à faire' : ''}',
              ),
              if (groups.isEmpty)
                const EmptyState(
                  icon: Icons.history_rounded,
                  title: 'Pas encore d’historique',
                  text: 'Les tâches terminées s’empileront ici, jour après jour. Une petite victoire suffit pour commencer.',
                )
              else
                for (final e in groups.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GroupHead(
                          dayLabel(e.value.first.completedAt!),
                          e.value.length,
                        ),
                        for (final t in e.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Material(
                              color: Tokens.surface,
                              borderRadius: BorderRadius.circular(
                                Tokens.radiusSm,
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  Tokens.radiusSm,
                                ),
                                onTap: () => openTaskEditor(context, task: t),
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    10,
                                    12,
                                    10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      Tokens.radiusSm,
                                    ),
                                    border: Border.all(color: Tokens.line),
                                  ),
                                  child: Row(
                                    children: [
                                      GestureDetector(
                                        onTap: () => store.setDone(t, false),
                                        child: Container(
                                          width: 20,
                                          height: 20,
                                          decoration: BoxDecoration(
                                            color: t.wontDo
                                                ? Tokens.surfaceMuted
                                                : a.soft,
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                          ),
                                          child: Icon(
                                            t.wontDo
                                                ? Icons.close_rounded
                                                : Icons.check_rounded,
                                            size: 13,
                                            color: t.wontDo
                                                ? Tokens.muted
                                                : a.strong,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text.rich(
                                              TextSpan(
                                                text: t.title,
                                                children: [
                                                  if (t.wontDo)
                                                    const WidgetSpan(
                                                      alignment:
                                                          PlaceholderAlignment
                                                              .middle,
                                                      child: Padding(
                                                        padding:
                                                            EdgeInsets.only(
                                                              left: 8,
                                                            ),
                                                        child: Pill(
                                                          'Pas à faire',
                                                          bg: Tokens
                                                              .surfaceMuted,
                                                          fg: Tokens.muted,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.8,
                                                fontWeight: FontWeight.w500,
                                                color: t.wontDo
                                                    ? Tokens.muted
                                                    : Tokens.textSoft,
                                              ),
                                            ),
                                            if (t.subtasks.isNotEmpty ||
                                                (store.settings.timeTracking &&
                                                    t.timeSpent > 0))
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 3,
                                                ),
                                                child: Text(
                                                  [
                                                    if (t.subtasks.isNotEmpty)
                                                      '${t.subtasks.length} sous-tâche${t.subtasks.length > 1 ? 's' : ''}',
                                                    if (store
                                                            .settings
                                                            .timeTracking &&
                                                        t.timeSpent > 0)
                                                      formatDuration(
                                                        t.timeSpent,
                                                      ),
                                                  ].join(' · '),
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: Tokens.muted2,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        formatTime(t.completedAt!),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Tokens.muted2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
