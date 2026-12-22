import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';

class Eyebrow extends StatelessWidget {
  final String text;
  const Eyebrow(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.1,
      color: context.colors.muted,
    ),
  );
}

/// Une vue : un panneau arrondi posé sur le fond gris, avec son en-tête fixe et,
/// au besoin, le bouton flottant carré.
class Panel extends StatelessWidget {
  final Widget header, body;
  final Widget? fab;
  const Panel({super.key, required this.header, required this.body, this.fab});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(Tokens.panelRadius);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: c.panelShadow,
            ),
            child: Material(
              color: c.bg,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Column(
                    children: [
                      header,
                      Expanded(child: body),
                    ],
                  ),
                  if (fab != null)
                    Positioned(right: 16, bottom: 16, child: fab!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// En-tête de panneau : titre, sous-titre, actions, et un filet dessous.
class PageHead extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  const PageHead({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: EdgeInsets.fromLTRB(leading == null ? 16 : 6, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.36,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Sélecteur de profil, comme en haut de la barre latérale du desktop.
class ProfileMenu extends StatelessWidget {
  const ProfileMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final c = context.colors;
    if (store.profiles.length < 2) return const SizedBox.shrink();
    final Profile? active = store.activeProfile;
    PopupMenuItem<String> item(String id, String label, Color dot) =>
        PopupMenuItem(
          value: id,
          height: 40,
          child: Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
              if ((active?.id ?? '') == id)
                Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: context.accent.color,
                ),
            ],
          ),
        );
    return PopupMenuButton<String>(
      tooltip: 'Changer de profil',
      position: PopupMenuPosition.under,
      onSelected: (id) => store.setActiveProfile(id.isEmpty ? null : id),
      itemBuilder: (_) => [
        item('', 'Tous les profils', c.muted2),
        for (final p in store.orderedProfiles) item(p.id, p.name, p.colorValue),
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active?.colorValue ?? c.surfaceMuted,
                borderRadius: BorderRadius.circular(7),
              ),
              child: active == null || active.name.isEmpty
                  ? Icon(Icons.layers_outlined, size: 15, color: c.textSoft)
                  : Text(
                      active.name.characters.first.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 90),
              child: Text(
                active?.name ?? 'Tous',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.textSoft,
                ),
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 16, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// Titre de section repliable : libellé en gras, compteur, chevron.
class GroupHead extends StatelessWidget {
  final String label;
  final int count;
  final bool collapsed, danger;
  final VoidCallback onToggle;
  const GroupHead(
    this.label,
    this.count, {
    super.key,
    required this.collapsed,
    required this.onToggle,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      expanded: !collapsed,
      child: InkWell(
        onTap: onToggle,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.15,
                  color: danger ? c.danger : c.text,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$count',
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ),
              AnimatedRotation(
                turns: collapsed ? -.25 : 0,
                duration: const Duration(milliseconds: 160),
                child: Icon(
                  Icons.expand_more_rounded,
                  size: 18,
                  color: c.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const Pill(this.text, {super.key, required this.bg, required this.fg});
  @override
  Widget build(BuildContext context) => Container(
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Center(
      widthFactor: 1,
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    ),
  );
}

enum BtnKind { primary, soft, ghost, danger }

class Btn extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final BtnKind kind;
  const Btn(
    this.label, {
    super.key,
    this.icon,
    this.onPressed,
    this.kind = BtnKind.primary,
  });

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final c = context.colors;
    final (bg, fg, border) = switch (kind) {
      BtnKind.primary => (a.fill, a.onAccent, Colors.transparent),
      BtnKind.soft => (a.soft, a.strong, Colors.transparent),
      BtnKind.ghost => (c.surface, c.textSoft, c.lineStrong),
      BtnKind.danger => (c.dangerSoft, c.danger, Colors.transparent),
    };
    return Opacity(
      opacity: onPressed == null ? 0.55 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: fg),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Le « + » flottant : un carré à coins arrondis, sans ombre.
class AddFab extends StatelessWidget {
  final VoidCallback onPressed;
  const AddFab({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Tooltip(
      message: 'Nouvelle tâche',
      child: Material(
        color: a.fill,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 48,
            child: Icon(Icons.add_rounded, color: a.onAccent, size: 24),
          ),
        ),
      ),
    );
  }
}

class Surface extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(Tokens.panelRadius),
      border: Border.all(color: context.colors.line),
    ),
    child: child,
  );
}

/// Illustration vide : deux orbes pastel et une carte avec une icône.
class EmptyState extends StatelessWidget {
  final String title, text;
  final IconData icon;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.title,
    required this.text,
    this.icon = Icons.check_rounded,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 56, 24, 40),
      child: Column(
        children: [
          SizedBox(
            width: 90,
            height: 76,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(left: 2, top: 10, child: _orb(54, a.soft)),
                Positioned(
                  right: 4,
                  bottom: 2,
                  child: _orb(
                    40,
                    Color.lerp(a.soft, const Color(0xFFF0A14A), .14)!,
                  ),
                ),
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.line),
                  ),
                  child: Icon(icon, color: a.color, size: 24),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, height: 1.5, color: c.muted),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }

  Widget _orb(double s, Color c) => Container(
    width: s,
    height: s,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );
}

/// Case à cocher carrée arrondie des tâches et sous-tâches. La bordure dit
/// l'état : rouge en retard, accent pour aujourd'hui, pointillés si commencée.
class TaskCheckbox extends StatelessWidget {
  final bool checked, wontDo, overdue, dueToday, started;
  const TaskCheckbox({
    super.key,
    required this.checked,
    this.wontDo = false,
    this.overdue = false,
    this.dueToday = false,
    this.started = false,
  });

  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    final c = context.colors;
    final border = wontDo
        ? c.lineStrong
        : checked
        ? a.fill
        : started || (dueToday && !overdue)
        ? a.color
        : overdue
        ? c.danger
        : c.controlBorder;
    return CustomPaint(
      foregroundPainter: BoxBorderPainter(border, dashed: started && !checked),
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: wontDo
              ? c.surfaceMuted
              : checked
              ? a.fill
              : c.surface,
          borderRadius: BorderRadius.circular(6),
        ),
        child: wontDo
            ? Icon(Icons.close_rounded, size: 12, color: c.muted)
            : checked
            ? Icon(Icons.check_rounded, size: 13, color: a.onAccent)
            : null,
      ),
    );
  }
}

class BoxBorderPainter extends CustomPainter {
  final Color color;
  final bool dashed;
  const BoxBorderPainter(this.color, {this.dashed = false});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.75),
          const Radius.circular(5.25),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (!dashed) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(BoxBorderPainter old) =>
      old.color != color || old.dashed != dashed;
}

/// Le logo de Verk : le monogramme « v. » sur une pastille à l'accent, suivi du
/// mot « verk. », comme dans la barre latérale de l'app desktop.
class VerkBrand extends StatelessWidget {
  final double size;
  const VerkBrand({super.key, this.size = 30});
  @override
  Widget build(BuildContext context) {
    final a = context.accent;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: a.color,
            borderRadius: BorderRadius.circular(size * .3),
          ),
          child: CustomPaint(painter: _MonogramPainter()),
        ),
        SizedBox(width: size / 3),
        Text.rich(
          TextSpan(
            text: 'verk',
            children: [
              TextSpan(
                text: '.',
                style: TextStyle(color: a.color),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: size * .58,
            fontWeight: FontWeight.w600,
            letterSpacing: -size * .02,
            color: context.colors.text,
          ),
        ),
      ],
    );
  }
}

/// Tracé du monogramme sur la grille 64 × 64 de verk/build/icon/appicon.svg.
class _MonogramPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64, size.height / 64);
    canvas.drawPath(
      Path()
        ..moveTo(17, 21.5)
        ..lineTo(27, 42.5)
        ..lineTo(37, 21.5),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      const Offset(46, 40.5),
      5.2,
      Paint()..color = Colors.white.withValues(alpha: .62),
    );
  }

  @override
  bool shouldRepaint(_MonogramPainter old) => false;
}
