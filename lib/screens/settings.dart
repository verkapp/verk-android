import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../sync.dart';
import '../dates.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final s = store.settings;
    final a = context.accent;
    final c = context.colors;

    void update({
      String? accent,
      String? themeMode,
      String? lightTheme,
      String? darkTheme,
      bool? timeTracking,
    }) => store.saveSettings(
      Settings(
        accent: accent ?? s.accent,
        themeMode: themeMode ?? s.themeMode,
        lightTheme: lightTheme ?? s.lightTheme,
        darkTheme: darkTheme ?? s.darkTheme,
        timeTracking: timeTracking ?? s.timeTracking,
        showMomentum: s.showMomentum,
      ),
    );

    // Thème affiché à l'instant, pour l'aperçu de l'accent « Du thème ».
    final current = c.theme;

    return Panel(
      header: const PageHead(
        title: 'Réglages',
        subtitle: 'Tout reste sur ton téléphone.',
      ),
      // Pas de ListView paresseuse : les champs de synchro gardent leur état.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section('Thème', [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    side: BorderSide(color: c.line),
                    selectedBackgroundColor: c.surfaceMuted,
                    selectedForegroundColor: c.text,
                    foregroundColor: c.muted,
                  ),
                  segments: const [
                    ButtonSegment(value: 'system', label: Text('Système')),
                    ButtonSegment(value: 'light', label: Text('Clair')),
                    ButtonSegment(value: 'dark', label: Text('Sombre')),
                  ],
                  selected: {s.themeMode},
                  onSelectionChanged: (v) => update(themeMode: v.first),
                ),
              ),
            ]),
            _Section('Thème clair', [
              _ThemeGrid(
                dark: false,
                selected: themeOrDefault(s.lightTheme, dark: false).id,
                onSelected: (id) => update(lightTheme: id),
              ),
            ]),
            _Section('Thème sombre', [
              _ThemeGrid(
                dark: true,
                selected: themeOrDefault(s.darkTheme, dark: true).id,
                onSelected: (id) => update(darkTheme: id),
              ),
            ]),
            _Section('Accent', [
              Text(
                'Une couleur pour les boutons, les repères et les petits détails.',
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 10,
                children: [
                  for (final ac in [
                    themeAccent(current),
                    for (final ac in accents) resolveAccent(ac.id, current),
                  ])
                    _Swatch(
                      accent: ac,
                      selected: s.accent == ac.id,
                      onTap: () => update(accent: ac.id),
                    ),
                ],
              ),
            ]),
            _Section('Tâches', [
              _Toggle(
                title: 'Suivi du temps',
                sub: 'Chronomètre une tâche dès que tu la commences.',
                value: s.timeTracking,
                onChanged: (v) => update(timeTracking: v),
              ),
            ]),
            _Section('Profils', [
              for (final p in store.orderedProfiles)
                _ProfileRow(profile: p, canDelete: store.profiles.length > 1),
              const SizedBox(height: 8),
              Btn(
                'Nouveau profil',
                icon: Icons.add_rounded,
                kind: BtnKind.soft,
                onPressed: () => _promptName(
                  context,
                  'Nouveau profil',
                  '',
                  (n) => store.createProfile(n),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Le report automatique déplace à demain (ou lundi) les tâches en retard '
                'ou prévues ce jour-là ; une tâche planifiée après l’heure choisie reste en place. '
                'Si l’app était fermée, le report se fait à son ouverture.',
                style: TextStyle(fontSize: 12, color: c.muted2),
              ),
            ]),
            const _SyncSection(),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  children: [
                    const VerkBrand(size: 26),
                    const SizedBox(height: 6),
                    Text(
                      'Android',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: a.strong.withValues(alpha: .6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aperçus miniatures des thèmes : fond, panneau, lignes et bouton.
class _ThemeGrid extends StatelessWidget {
  final bool dark;
  final String selected;
  final ValueChanged<String> onSelected;
  const _ThemeGrid({
    required this.dark,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = (box.maxWidth / 100).floor().clamp(2, 5);
      final width = (box.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 10,
        children: [
          for (final t in verkThemes.where((t) => t.dark == dark))
            SizedBox(width: width, child: _card(context, t)),
        ],
      );
    },
  );

  Widget _card(BuildContext context, VerkTheme t) {
    final on = t.id == selected;
    Widget line(Color box, Color bar, double width) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              border: Border.all(color: box),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 4),
          Container(width: width, height: 3, color: bar),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: on,
      label: t.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onSelected(t.id),
        child: Column(
          children: [
            Container(
              height: 58,
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 4),
              decoration: BoxDecoration(
                color: t.chrome,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: on ? context.accent.color : context.colors.line,
                  width: on ? 2 : 1,
                ),
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 7, 4, 0),
                decoration: BoxDecoration(
                  color: t.bg,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Stack(
                  children: [
                    Column(
                      children: [
                        line(t.accent, t.text, 30),
                        line(t.muted, t.textSoft, 20),
                        line(t.danger, t.muted, 26),
                      ],
                    ),
                    Positioned(
                      right: 0,
                      bottom: 4,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: t.accent,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              t.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                color: on ? context.colors.text : context.colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final Accent accent;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: SizedBox(
      width: 62,
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.soft,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? accent.color : Colors.transparent,
                width: 2,
              ),
            ),
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: accent.fill,
                shape: BoxShape.circle,
              ),
              child: selected
                  ? Icon(Icons.check_rounded, size: 13, color: accent.onAccent)
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            accent.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              color: selected ? context.colors.text : context.colors.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _promptName(
  BuildContext context,
  String title,
  String initial,
  void Function(String) onOk,
) async {
  final c = TextEditingController(text: initial);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLength: 40,
        decoration: const InputDecoration(
          hintText: 'Nom du profil',
          counterText: '',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(d, true),
          child: const Text(
            'OK',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  if (ok == true && c.text.trim().isNotEmpty) onOk(c.text);
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section(this.title, this.children);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 10),
          child: Eyebrow(title),
        ),
        Surface(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ],
    ),
  );
}

class _Toggle extends StatelessWidget {
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Toggle({
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: TextStyle(fontSize: 12.5, color: context.colors.muted),
            ),
          ],
        ),
      ),
      Switch(value: value, onChanged: onChanged),
    ],
  );
}

class _ProfileRow extends StatelessWidget {
  final Profile profile;
  final bool canDelete;
  const _ProfileRow({required this.profile, required this.canDelete});

  @override
  Widget build(BuildContext context) {
    final store = context.read<TodoStore>();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(context, store),
          _AutoDefer(profile: profile),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, TodoStore store) {
    return Row(
      children: [
        PopupMenuButton<int>(
          tooltip: 'Couleur',
          onSelected: (i) => store.updateProfile(
            profile,
            profile.name,
            toHex(profileColors[i]),
          ),
          itemBuilder: (_) => [
            for (var i = 0; i < profileColors.length; i++)
              PopupMenuItem(
                value: i,
                child: Row(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: profileColors[i],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(accents[i].label),
                  ],
                ),
              ),
          ],
          child: Container(
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: profile.colorValue,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Expanded(
          child: Text(
            profile.name,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
        ),
        IconButton(
          icon: Icon(
            Icons.edit_outlined,
            size: 18,
            color: context.colors.muted,
          ),
          onPressed: () => _promptName(
            context,
            'Renommer le profil',
            profile.name,
            (n) => store.updateProfile(profile, n, profile.color),
          ),
        ),
        if (canDelete)
          IconButton(
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: context.colors.danger,
            ),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  title: Text(
                    'Supprimer « ${profile.name} » ?',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  content: Text(
                    'Ses tâches seront déplacées vers le profil suivant.',
                    style: TextStyle(color: context.colors.muted),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(d, false),
                      child: const Text('Annuler'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(d, true),
                      child: Text(
                        'Supprimer',
                        style: TextStyle(color: context.colors.danger),
                      ),
                    ),
                  ],
                ),
              );
              if (ok == true) store.deleteProfile(profile);
            },
          ),
      ],
    );
  }
}

/// Report automatique d'un profil : interrupteur + heure, comme sur le desktop.
class _AutoDefer extends StatelessWidget {
  static const _defaultAt = '18:00';
  final Profile profile;
  const _AutoDefer({required this.profile});

  Future<void> _pickTime(BuildContext context, TodoStore store) async {
    final current = parseClock(profile.autoDeferAt);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: current?.hour ?? 18,
        minute: current?.minute ?? 0,
      ),
      helpText: 'Heure du report',
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    final at = '${two(picked.hour)}:${two(picked.minute)}';
    if (at != profile.autoDeferAt) store.setProfileAutoDefer(profile, at);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<TodoStore>();
    final a = context.accent;
    final on = profile.autoDeferAt.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(left: 34),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Reporter les tâches du jour non terminées',
              style: TextStyle(fontSize: 12.5, color: context.colors.muted),
            ),
          ),
          if (on)
            TextButton(
              onPressed: () => _pickTime(context, store),
              style: TextButton.styleFrom(
                foregroundColor: a.strong,
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text('à ${profile.autoDeferAt}'),
            ),
          Switch(
            value: on,
            onChanged: (v) =>
                store.setProfileAutoDefer(profile, v ? _defaultAt : ''),
          ),
        ],
      ),
    );
  }
}

/// Synchronisation git optionnelle : mêmes principes que l'app desktop.
class _SyncSection extends StatefulWidget {
  const _SyncSection();
  @override
  State<_SyncSection> createState() => _SyncSectionState();
}

class _SyncSectionState extends State<_SyncSection> {
  late final TextEditingController _remote;
  late final TextEditingController _user;
  late final TextEditingController _token;
  bool _connecting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = context.read<TodoStore>().sync;
    _remote = TextEditingController(text: c.remote);
    _user = TextEditingController(text: c.user);
    _token = TextEditingController(text: c.token);
  }

  @override
  void dispose() {
    _remote.dispose();
    _user.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final store = context.read<TodoStore>();
    final sync = context.read<SyncService>();
    final remote = _remote.text.trim();
    if (!remote.startsWith('https://')) {
      setState(() => _error = 'Utilise l’adresse HTTPS du dépôt (https://…).');
      return;
    }
    if (_token.text.trim().isEmpty) {
      setState(
        () => _error = 'Un token d’accès est nécessaire pour un dépôt privé.',
      );
      return;
    }
    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final branch = await sync.detectBranch(
        remote,
        _user.text.trim(),
        _token.text.trim(),
      );
      store.saveSync(
        SyncConfig(
          remote: remote,
          user: _user.text.trim().isEmpty ? 'git' : _user.text.trim(),
          token: _token.text.trim(),
          branch: branch,
          enabled: true,
        ),
      );
      await sync.run();
    } catch (e) {
      if (mounted) setState(() => _error = 'Dépôt inaccessible : $e');
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final sync = context.watch<SyncService>();
    final c = store.sync;
    final a = context.accent;

    String status() {
      if (sync.syncing) return 'Synchronisation en cours…';
      if (c.lastAt == 0) return 'Pas encore synchronisé.';
      final d = dt(c.lastAt);
      return 'Dernière synchro : ${formatShortDate(c.lastAt)} à ${two(d.hour)}:${two(d.minute)}';
    }

    return _Section('Synchronisation git', [
      if (!c.configured) ...[
        Text(
          'Retrouve tes tâches sur tes autres appareils via un dépôt git privé (celui de l’app desktop, par exemple).',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: context.colors.muted,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _remote,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Adresse du dépôt',
            hintText: 'https://github.com/toi/todo-data.git',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _user,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Utilisateur',
            hintText: 'git',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _token,
          obscureText: true,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Token d’accès personnel',
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Le token est gardé sur ce téléphone uniquement. Limite-le à ce dépôt, avec le droit « Contents : lecture et écriture ».',
          style: TextStyle(
            fontSize: 11.5,
            height: 1.4,
            color: context.colors.muted2,
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: TextStyle(fontSize: 12.5, color: context.colors.danger),
          ),
        ],
        const SizedBox(height: 14),
        Btn(
          _connecting ? 'Connexion…' : 'Connecter et synchroniser',
          icon: Icons.sync_rounded,
          onPressed: _connecting ? null : _connect,
        ),
      ] else ...[
        Row(
          children: [
            Icon(Icons.cloud_done_outlined, size: 18, color: a.strong),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                c.remote.replaceFirst('https://', ''),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Pill(c.branch, bg: a.soft, fg: a.strong),
          ],
        ),
        const SizedBox(height: 12),
        _Toggle(
          title: 'Synchronisation automatique',
          sub: 'Envoi quelques secondes après chaque changement, récupération à l’ouverture.',
          value: c.enabled,
          onChanged: (v) {
            c.enabled = v;
            store.saveSync(c);
            if (v) sync.requestSync();
          },
        ),
        const SizedBox(height: 10),
        Text(
          status(),
          style: TextStyle(fontSize: 12.5, color: context.colors.muted),
        ),
        if (c.lastError.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.colors.dangerSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: context.colors.danger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    c.lastError,
                    style: TextStyle(
                      fontSize: 12.2,
                      height: 1.4,
                      color: context.colors.danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Btn(
                sync.syncing ? 'Synchronisation…' : 'Synchroniser',
                icon: Icons.sync_rounded,
                onPressed: sync.syncing ? null : () => sync.run(),
              ),
            ),
            const SizedBox(width: 10),
            Btn(
              'Déconnecter',
              kind: BtnKind.ghost,
              onPressed: sync.syncing
                  ? null
                  : () async {
                      await sync.disconnect();
                      if (!mounted) return;
                      _token.clear();
                      setState(() => _error = null);
                    },
            ),
          ],
        ),
      ],
    ]);
  }
}
