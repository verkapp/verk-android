import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';

/// Étiquette en pastille colorée (task-tags du desktop).
class TagPill extends StatelessWidget {
  final Tag tag;

  /// Fourni dans l'éditeur : la pastille grandit et peut être retirée.
  final VoidCallback? onRemove;
  const TagPill(this.tag, {super.key, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final color = tag.colorValue;
    final fg = Color.lerp(context.colors.text, color, .72)!;
    final large = onRemove != null;
    return Container(
      height: large ? 30 : 17,
      padding: EdgeInsets.only(left: large ? 10 : 6, right: large ? 0 : 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              tag.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: large ? 12.5 : 11,
                height: 1,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
          if (onRemove != null)
            InkResponse(
              onTap: onRemove,
              radius: 16,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.close_rounded,
                  size: 13,
                  color: fg,
                  semanticLabel: 'Retirer ${tag.name}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// « verk » trouve « Verk » et « vérk ».
String _fold(String value) {
  const from = 'àâäáãçéèêëíîïìñóôöòõúûüùýÿ';
  const to = 'aaaaaceeeeiiiinooooouuuuyy';
  return value.toLowerCase().trim().split('').map((ch) {
    final i = from.indexOf(ch);
    return i < 0 ? ch : to[i];
  }).join();
}

/// Les étiquettes d'une tâche, avec un « + » qui ouvre le sélecteur.
class TagPicker extends StatelessWidget {
  final List<String> value;
  final ValueChanged<List<String>> onChanged;
  const TagPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final c = context.colors;
    final byId = {for (final g in store.tags) g.id: g};
    final chosen = [for (final id in value) ?byId[id]];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in chosen)
          TagPill(
            tag,
            onRemove: () =>
                onChanged(value.where((id) => id != tag.id).toList()),
          ),
        InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            backgroundColor: c.surface,
            builder: (_) => _TagSheet(initial: value, onChanged: onChanged),
          ),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.lineStrong),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 15, color: c.muted),
                if (chosen.isEmpty) ...[
                  const SizedBox(width: 5),
                  Text(
                    'Ajouter une étiquette',
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TagSheet extends StatefulWidget {
  final List<String> initial;
  final ValueChanged<List<String>> onChanged;
  const _TagSheet({required this.initial, required this.onChanged});
  @override
  State<_TagSheet> createState() => _TagSheetState();
}

class _TagSheetState extends State<_TagSheet> {
  final _query = TextEditingController();
  late List<String> _value = [...widget.initial];

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _set(List<String> next) {
    setState(() => _value = next);
    widget.onChanged(next);
  }

  void _toggle(String id) {
    if (_value.contains(id)) {
      _set(_value.where((v) => v != id).toList());
    } else if (_value.length < TodoStore.maxTaskTags) {
      _set([..._value, id]);
    }
  }

  void _create() {
    final tag = context.read<TodoStore>().createTag(_query.text);
    if (tag == null) return;
    _query.clear();
    if (_value.contains(tag.id)) {
      setState(() {});
    } else {
      _toggle(tag.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final c = context.colors;
    final a = context.accent;
    final q = _fold(_query.text);
    final matches = store.tags
        .where((g) => q.isEmpty || _fold(g.name).contains(q))
        .toList();
    final canCreate =
        q.isNotEmpty && !store.tags.any((g) => _fold(g.name) == q);

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .5,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _query,
              maxLength: TodoStore.maxTagName,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (canCreate) _create();
              },
              decoration: const InputDecoration(
                hintText: 'Chercher ou créer…',
                counterText: '',
                isDense: true,
              ),
            ),
            const SizedBox(height: 4),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final tag in matches)
                    ListTile(
                      dense: true,
                      minLeadingWidth: 10,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      leading: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: tag.colorValue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(
                        tag.name,
                        style: TextStyle(fontSize: 14, color: c.text),
                      ),
                      trailing: _value.contains(tag.id)
                          ? Icon(Icons.check_rounded, color: a.color, size: 18)
                          : null,
                      onTap: () => _toggle(tag.id),
                    ),
                  if (canCreate)
                    ListTile(
                      dense: true,
                      minLeadingWidth: 10,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      leading: Icon(Icons.add_rounded, color: a.strong),
                      title: Text(
                        'Créer « ${_query.text.trim()} »',
                        style: TextStyle(fontSize: 14, color: a.strong),
                      ),
                      onTap: _create,
                    ),
                  if (matches.isEmpty && !canCreate)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Tape un nom pour créer une étiquette.',
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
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
