import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tags.dart';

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
  late List<String> _tags;
  bool _tagsTouched = false;

  @override
  void initState() {
    super.initState();
    _task = widget.task;
    _title = TextEditingController(
      text: _task?.title ?? widget.initialTitle ?? '',
    );
    _tags = [...?_task?.tags];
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
        tags: _tags,
      );
    } else {
      store.updateTask(
        _task!,
        title: _title.text,
        description: _desc.text,
        dueAt: _dueAt,
        profileId: _profileId,
        tags: _tagsTouched ? _tags : null,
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
        title: const Text(
          'Supprimer cette tâche ?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Elle sera définitivement effacée, avec ses sous-tâches.',
          style: TextStyle(color: c.colors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              'Supprimer',
              style: TextStyle(
                color: c.colors.danger,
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
    final c = context.colors;
    final task = _task;
    final slot = task == null ? null : formatSlot(task);

    return Panel(
      header: PageHead(
        title: task == null ? 'Nouvelle' : 'Tâche',
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: c.muted),
          tooltip: 'Fermer',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (task != null && !task.done)
            IconButton(
              icon: Icon(Icons.block_rounded, color: c.muted, size: 20),
              tooltip: 'Ne pas faire',
              visualDensity: VisualDensity.compact,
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
              icon: Icon(
                Icons.delete_outline_rounded,
                color: c.danger,
                size: 20,
              ),
              tooltip: 'Supprimer',
              visualDensity: VisualDensity.compact,
              onPressed: _delete,
            ),
          const SizedBox(width: 4),
          Btn('Enregistrer', onPressed: _save),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          TextField(
            controller: _title,
            autofocus: task == null,
            maxLength: 240,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.36,
            ),
            decoration: const InputDecoration(
              hintText: 'Que faut-il faire ?',
              counterText: '',
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 8),
            ),
          ),
          const SizedBox(height: 8),
          const _Label('Échéance', Icons.calendar_today_rounded),
          Row(
            children: [
              Expanded(
                child: _PickerField(
                  icon: Icons.flag_outlined,
                  text: _date == null ? 'Sans date' : formatMediumDate(_date!),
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
              const SizedBox(width: 8),
              SizedBox(
                width: 116,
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
          if (slot != null) ...[
            const SizedBox(height: 16),
            const _Label('Créneau', Icons.schedule_rounded),
            Text(slot, style: TextStyle(fontSize: 13.5, color: c.textSoft)),
          ],
          const SizedBox(height: 16),
          const _Label('Étiquettes', Icons.sell_outlined),
          TagPicker(
            value: _tags,
            onChanged: (v) => setState(() {
              _tags = v;
              _tagsTouched = true;
            }),
          ),
          if (store.profiles.length > 1) ...[
            const SizedBox(height: 16),
            const _Label('Profil', Icons.folder_outlined),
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
                    selectedColor: c.surfaceMuted,
                    backgroundColor: c.surface,
                    side: BorderSide(
                      color: _profileId == p.id ? c.lineStrong : c.line,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _profileId == p.id ? c.text : c.muted,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          const _Label('Description', Icons.notes_rounded),
          TextField(
            controller: _desc,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 13.5, height: 1.5),
            decoration: const InputDecoration(
              hintText: 'Détails, contexte, liens…',
            ),
          ),
          if (task != null) ...[
            const SizedBox(height: 22),
            _Subtasks(task: task, controller: _newSub),
            const SizedBox(height: 20),
            Text(
              'Créée ${createdAgo(task.createdAt)}'
              '${store.settings.timeTracking && elapsedMs(task) > 0 ? ' · ${formatDuration(elapsedMs(task))} passées' : ''}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: c.muted2),
            ),
          ],
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  final IconData icon;
  const _Label(this.text, this.icon);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      children: [
        Icon(icon, size: 13, color: context.colors.muted),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: context.colors.muted,
          ),
        ),
      ],
    ),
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
    final c = context.colors;
    return Opacity(
      opacity: onTap == null ? .5 : 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 42,
          padding: const EdgeInsets.only(left: 11, right: 2),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.lineStrong),
          ),
          child: Row(
            children: [
              Icon(icon, size: 15, color: active ? a.color : c.muted2),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: active ? c.text : c.muted2,
                  ),
                ),
              ),
              if (onClear != null)
                IconButton(
                  onPressed: onClear,
                  icon: Icon(Icons.close_rounded, size: 15, color: c.muted),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 30),
                  padding: EdgeInsets.zero,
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
    final c = context.colors;
    final done = task.subtasks.where((s) => s.done).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              const Text(
                'Sous-tâches',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  task.subtasks.isEmpty ? '' : '$done/${task.subtasks.length}',
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ),
            ],
          ),
        ),
        ReorderableListView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: task.subtasks.length,
          onReorderItem: (o, n) => store.reorderSubtasks(task, o, n),
          itemBuilder: (_, i) {
            final s = task.subtasks[i];
            return Material(
              key: ValueKey(s.id),
              color: c.bg,
              child: Row(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => store.toggleSubtask(s),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 11, 11, 11),
                      child: TaskCheckbox(checked: s.done),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      s.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: s.done ? c.muted : c.text,
                        decoration: s.done ? TextDecoration.lineThrough : null,
                        decorationColor: c.strike,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => store.deleteSubtask(task, s),
                    icon: Icon(Icons.close_rounded, size: 16, color: c.muted2),
                    visualDensity: VisualDensity.compact,
                  ),
                  ReorderableDragStartListener(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 16,
                        color: c.muted2,
                      ),
                    ),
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
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            prefixIconConstraints: const BoxConstraints(minWidth: 31),
            prefixIcon: Icon(Icons.add_rounded, size: 18, color: c.muted2),
          ),
        ),
      ],
    );
  }
}
