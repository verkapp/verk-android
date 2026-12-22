import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../store.dart';
import '../widgets/common.dart';
import '../widgets/sync_refresh.dart';
import '../widgets/task_card.dart';
import 'task_editor.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final groups = store.history;
    final completed = store.completedTasks;
    final total = completed.length;
    final dropped = store.doneTasks.length - total;
    final weekAgo = nowMs() - 7 * 86400000;
    final week = completed.where((t) => t.completedAt! >= weekAgo).length;
    final collapsed = store.collapsedSections;

    return Panel(
      header: PageHead(
        title: 'Terminées',
        subtitle:
            '$total tâche${total > 1 ? 's terminées' : ' terminée'}'
            '${week > 0 && week < total ? ' · $week ces 7 derniers jours' : ''}'
            '${dropped > 0 ? ' · $dropped pas à faire' : ''}',
        actions: const [ProfileMenu()],
      ),
      body: SyncRefresh(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 32),
          children: [
            if (groups.isEmpty)
              const EmptyState(
                icon: Icons.history_rounded,
                title: 'Pas encore d’historique',
                text: 'Les tâches terminées s’empileront ici, jour après jour. Une petite victoire suffit pour commencer.',
              )
            else
              for (final e in groups.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    children: [
                      GroupHead(
                        dayLabel(e.value.first.completedAt!),
                        e.value.length,
                        collapsed: collapsed.contains('done:${e.key}'),
                        onToggle: () => store.toggleSection('done:${e.key}'),
                      ),
                      if (!collapsed.contains('done:${e.key}'))
                        for (final t in e.value)
                          TaskCard(
                            key: ValueKey(t.id),
                            task: t,
                            tags: store.tagsOf(t),
                            timeTracking: store.settings.timeTracking,
                            trailing: formatTime(t.completedAt!),
                            onOpen: () => openTaskEditor(context, task: t),
                            onToggle: () => store.setDone(t, false),
                          ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
