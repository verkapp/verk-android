import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../sync.dart';
import '../theme.dart';

/// Pull to refresh : lance une synchronisation git. Sans dépôt configuré, il le dit
/// plutôt que de tourner dans le vide.
class SyncRefresh extends StatelessWidget {
  final Widget child;
  const SyncRefresh({super.key, required this.child});

  Future<void> _refresh(BuildContext context) async {
    final store = context.read<TodoStore>();
    final sync = context.read<SyncService>();
    final messenger = ScaffoldMessenger.of(context);

    void toast(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
      );

    if (!store.sync.configured) {
      toast('Synchronisation git non configurée (Réglages).');
      return;
    }
    if (sync.syncing) return;
    final ok = await sync.run();
    if (!ok) toast('Synchronisation impossible : ${store.sync.lastError}');
  }

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      color: a.color,
      backgroundColor: context.colors.surface,
      child: child,
    );
  }
}
