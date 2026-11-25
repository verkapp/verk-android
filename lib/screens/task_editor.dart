import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

Future<bool?> openTaskEditor(
  BuildContext context, {
  Task? task,
  String? initialTitle,
}) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => TaskEditor(task: task, initialTitle: initialTitle),
    ),
  );
}

class TaskEditor extends StatefulWidget {
  final Task? task;
  final String? initialTitle;
  const TaskEditor({super.key, this.task, this.initialTitle});
  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  late final TextEditingController _title;
  late final TextEditingController _desc;
  final _newSub = TextEditingController();
  late DateTime? _date;
  TimeOfDay? _time;
  late String _profileId;
  Task? _task;

  @override
  void initState() {
    super.initState();
    _task = widget.task;
    _title = TextEditingController(
      text: _task?.title ?? widget.initialTitle ?? '',
    );
    _title.selection = TextSelection.collapsed(offset: _title.text.length);
    _desc = TextEditingController(text: _task?.description ?? '');
    final due = _task?.dueAt;
    _date = due == null ? null : startOfDay(dt(due));
    _time = due != null && hasSpecificTime(due)
        ? TimeOfDay.fromDateTime(dt(due))
        : null;
    final store = context.read<TodoStore>();
    _profileId =
        _task?.profileId ??
        store.activeProfileId ??
        store.orderedProfiles.first.id;
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _newSub.dispose();
    super.dispose();
  }

  int? get _dueAt {
    final d = _date;
    if (d == null) return null;
    final t = _time;
    return DateTime(
      d.year,
      d.month,
      d.day,
      t?.hour ?? 23,
      t?.minute ?? 59,
    ).millisecondsSinceEpoch;
  }

  void _save() {
    final store = context.read<TodoStore>();
    if (_title.text.trim().isEmpty) return;
    if (_task == null) {
      store.createTask(
        _title.text,
        description: _desc.text,
        dueAt: _dueAt,
        profileId: _profileId,
      );
    } else {
      store.updateTask(
        _task!,
        title: _title.text,
        description: _desc.text,
        dueAt: _dueAt,
        profileId: _profileId,
      );
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      locale: const Locale('fr', 'FR'),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.radius),
        ),
        title: const Text(
          'Supprimer cette tâche ?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        content: const Text(
          'Elle sera définitivement effacée, avec ses sous-tâches.',
          style: TextStyle(color: Tokens.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text(
              'Supprimer',
              style: TextStyle(
                color: Tokens.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      context.read<TodoStore>().deleteTask(_task!);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final a = context.accent;
    final task = _task;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Tokens.muted),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          task == null ? 'Nouvelle tâche' : 'Modifier la tâche',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          if (task != null && !task.done)
            IconButton(
              icon: const Icon(Icons.block_rounded, color: Tokens.muted),
              tooltip: 'Ne pas faire',
              onPressed: () {
                final messenger = ScaffoldMessenger.of(context);
                store.setWontDo(task);
                Navigator.pop(context);
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text('Tâche classée comme pas à faire.'),
                      duration: Duration(seconds: 2),
                    ),
                  );
              },
            ),
          if (task != null)
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Tokens.danger,
              ),
              tooltip: 'Supprimer',
              onPressed: _delete,
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: Center(
              child: SizedBox(
                height: 36,
                child: Btn('Enregistrer', onPressed: _save),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const _Label('Titre'),
            TextField(
              controller: _title,
              autofocus: task == null,
              maxLength: 240,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                hintText: 'Que faut-il faire ?',
                counterText: '',
              ),
            ),
            const SizedBox(height: 18),
            const _Label('Description'),
            TextField(
              controller: _desc,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 13.5),
              decoration: const InputDecoration(
                hintText: 'Détails, contexte, liens…',
              ),
            ),
            const SizedBox(height: 18),
            const _Label('Échéance'),
            Row(
              children: [
                Expanded(
                  child: _PickerField(
                    icon: Icons.calendar_today_rounded,
                    text: _date == null ? 'Sans date' : formatLongDate(_date!),
                    active: _date != null,
                    onTap: _pickDate,
                    onClear: _date == null
                        ? null
                        : () => setState(() {
                            _date = null;
                            _time = null;
                          }),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 130,
                  child: _PickerField(
                    icon: Icons.schedule_rounded,
                    text: _time == null
                        ? 'Heure'
                        : '${two(_time!.hour)}:${two(_time!.minute)}',
                    active: _time != null,
                    onTap: _date == null ? null : _pickTime,
                    onClear: _time == null
                        ? null
                        : () => setState(() => _time = null),
                  ),
                ),
              ],
            ),
            if (store.profiles.length > 1) ...[
              const SizedBox(height: 18),
              const _Label('Profil'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in store.orderedProfiles)
                    ChoiceChip(
                      label: Text(p.name),
                      selected: _profileId == p.id,
                      onSelected: (_) => setState(() => _profileId = p.id),
                      avatar: CircleAvatar(
                        radius: 4,
                        backgroundColor: p.colorValue,
                      ),
                      showCheckmark: false,
                      selectedColor: a.soft,
                      backgroundColor: Tokens.surface,
                      side: BorderSide(
                        color: _profileId == p.id
                            ? a.color.withValues(alpha: .2)
                            : Tokens.line,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _profileId == p.id ? a.strong : Tokens.textSoft,
                      ),
                    ),
                ],
              ),
            ],
            if (task != null) ...[
              const SizedBox(height: 26),
              _Subtasks(task: task, controller: _newSub),
              const SizedBox(height: 20),
              Center(
                child: Text(
                  'Créée ${createdAgo(task.createdAt)}'
                  '${store.settings.timeTracking && elapsedMs(task) > 0 ? ' · ${formatDuration(elapsedMs(task))} passées' : ''}',
                  style: const TextStyle(fontSize: 11.5, color: Tokens.muted2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7, left: 2),
    child: Eyebrow(text),
  );
}

class _PickerField extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool active;
  final VoidCallback? onTap, onClear;
  const _PickerField({
    required this.icon,
    required this.text,
    required this.active,
    this.onTap,
    this.onClear,
  });
  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Opacity(
      opacity: onTap == null ? .5 : 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.only(left: 12, right: 4),
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Tokens.lineStrong),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: active ? a.color : Tokens.muted2),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: active ? Tokens.text : Tokens.muted2,
                    fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
              if (onClear != null)
                IconButton(
                  onPressed: onClear,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: Tokens.muted,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Subtasks extends StatelessWidget {
  final Task task;
  final TextEditingController controller;
  const _Subtasks({required this.task, required this.controller});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final a = context.accent;
    final done = task.subtasks.where((s) => s.done).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Eyebrow('Sous-tâches'),
            const SizedBox(width: 8),
            if (task.subtasks.isNotEmpty)
              Text(
                '$done/${task.subtasks.length}',
                style: const TextStyle(fontSize: 11.5, color: Tokens.muted),
              ),
          ],
        ),
        if (task.subtasks.isNotEmpty) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: subtaskProgress(task) / 100,
              minHeight: 4,
              backgroundColor: Tokens.surfaceMuted,
              valueColor: AlwaysStoppedAnimation(a.color),
            ),
          ),
        ],
        const SizedBox(height: 10),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: task.subtasks.length,
          onReorderItem: (o, n) => store.reorderSubtasks(task, o, n),
          itemBuilder: (_, i) {
            final s = task.subtasks[i];
            return Container(
              key: ValueKey(s.id),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: Tokens.surface,
                borderRadius: BorderRadius.circular(Tokens.radiusSm),
                border: Border.all(color: Tokens.line),
              ),
              child: Row(
                children: [
                  ReorderableDragStartListener(
                    index: i,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 17,
                        color: Tokens.muted2,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => store.toggleSubtask(s),
                    child: Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(
                        color: s.done ? a.color : Tokens.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: s.done ? a.color : Tokens.checkBorder,
                          width: 1.5,
                        ),
                      ),
                      child: s.done
                          ? const Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      s.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: s.done ? Tokens.muted : Tokens.text,
                        decoration: s.done ? TextDecoration.lineThrough : null,
                        decorationColor: const Color(0xFFCBC6BF),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => store.deleteSubtask(task, s),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: Tokens.muted2,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            );
          },
        ),
        TextField(
          controller: controller,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) {
            store.addSubtask(task, v);
            controller.clear();
          },
          style: const TextStyle(fontSize: 13.5),
          decoration: InputDecoration(
            hintText: 'Ajouter une sous-tâche…',
            prefixIcon: Icon(Icons.add_rounded, size: 18, color: a.strong),
          ),
        ),
      ],
    );
  }
}
