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

    void update({String? accent, bool? timeTracking, bool? showMomentum}) =>
        store.saveSettings(
          Settings(
            accent: accent ?? s.accent,
            timeTracking: timeTracking ?? s.timeTracking,
            showMomentum: showMomentum ?? s.showMomentum,
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            const PageHead(
              eyebrow: 'Préférences',
              title: 'Réglages',
              subtitle: 'Tout reste sur ton téléphone.',
            ),
            _Section('Apparence', [
              const Text(
                'Couleur d’accent',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'Boutons, cases, badges et halos.',
                style: TextStyle(fontSize: 12.5, color: Tokens.muted),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final ac in accents)
                    GestureDetector(
                      onTap: () => update(accent: ac.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 96,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: ac.soft,
                          borderRadius: BorderRadius.circular(Tokens.radiusSm),
                          border: Border.all(
                            color: s.accent == ac.id
                                ? ac.color
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: ac.color,
                                shape: BoxShape.circle,
                              ),
                              child: s.accent == ac.id
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ac.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ac.strong,
                              ),
                            ),
                          ],
                        ),
                      ),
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
              const Text(
                'Le report automatique déplace à demain (ou lundi) les tâches en retard '
                'ou prévues ce jour-là ; une tâche planifiée après l’heure choisie reste en place. '
                'Si l’app était fermée, le report se fait à son ouverture.',
                style: TextStyle(fontSize: 12, color: Tokens.muted2),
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
      backgroundColor: Tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.radius),
      ),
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
              style: const TextStyle(fontSize: 12.5, color: Tokens.muted),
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
          color: Tokens.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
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
          icon: const Icon(Icons.edit_outlined, size: 18, color: Tokens.muted),
          onPressed: () => _promptName(
            context,
            'Renommer le profil',
            profile.name,
            (n) => store.updateProfile(profile, n, profile.color),
          ),
        ),
        if (canDelete)
          IconButton(
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: Tokens.danger,
            ),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  backgroundColor: Tokens.surface,
                  title: Text(
                    'Supprimer « ${profile.name} » ?',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  content: const Text(
                    'Ses tâches seront déplacées vers le profil suivant.',
                    style: TextStyle(color: Tokens.muted),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(d, false),
                      child: const Text('Annuler'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(d, true),
                      child: const Text(
                        'Supprimer',
                        style: TextStyle(color: Tokens.danger),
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
          const Expanded(
            child: Text(
              'Reporter les tâches du jour non terminées',
              style: TextStyle(fontSize: 12.5, color: Tokens.muted),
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
        const Text(
          'Retrouve tes tâches sur tes autres appareils via un dépôt git privé (celui de l’app desktop, par exemple).',
          style: TextStyle(fontSize: 12.5, height: 1.45, color: Tokens.muted),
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
        const Text(
          'Le token est gardé sur ce téléphone uniquement. Limite-le à ce dépôt, avec le droit « Contents : lecture et écriture ».',
          style: TextStyle(fontSize: 11.5, height: 1.4, color: Tokens.muted2),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: const TextStyle(fontSize: 12.5, color: Tokens.danger),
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
          style: const TextStyle(fontSize: 12.5, color: Tokens.muted),
        ),
        if (c.lastError.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Tokens.dangerSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: Tokens.danger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    c.lastError,
                    style: const TextStyle(
                      fontSize: 12.2,
                      height: 1.4,
                      color: Tokens.danger,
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
