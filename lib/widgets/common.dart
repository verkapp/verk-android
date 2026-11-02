import 'package:flutter/material.dart';

import '../theme.dart';

class Eyebrow extends StatelessWidget {
  final String text;
  const Eyebrow(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.1,
      color: Tokens.muted,
    ),
  );
}

class PageHead extends StatelessWidget {
  final String eyebrow, title;
  final String? subtitle;
  const PageHead({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow),
        const SizedBox(height: 7),
        Text(
          title,
          style: const TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.9,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 7),
          Text(
            subtitle!,
            style: const TextStyle(fontSize: 13.5, color: Tokens.muted),
          ),
        ],
      ],
    ),
  );
}

class GroupHead extends StatelessWidget {
  final String label;
  final int count;
  const GroupHead(this.label, this.count, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 0, 0, 11),
    child: Row(
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            color: Tokens.muted,
          ),
        ),
        const SizedBox(width: 9),
        Container(
          constraints: const BoxConstraints(minWidth: 18),
          height: 18,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Tokens.surfaceMuted,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Tokens.muted,
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Divider(height: 1, color: Tokens.line)),
      ],
    ),
  );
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
    final (bg, fg, border) = switch (kind) {
      BtnKind.primary => (a.color, Colors.white, Colors.transparent),
      BtnKind.soft => (a.soft, a.strong, Colors.transparent),
      BtnKind.ghost => (Tokens.surface, Tokens.textSoft, Tokens.lineStrong),
      BtnKind.danger => (Tokens.dangerSoft, Tokens.danger, Colors.transparent),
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
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: kind == BtnKind.primary
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: a.color.withValues(alpha: .35),
                        blurRadius: 18,
                        spreadRadius: -12,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  )
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: fg),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: fg,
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

class Surface extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? borderColor;
  final List<BoxShadow> shadow;
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Tokens.surface,
    this.borderColor,
    this.shadow = Tokens.shadowSm,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(Tokens.radius),
      border: Border.all(color: borderColor ?? Tokens.line),
      boxShadow: shadow,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 54, 24, 40),
      child: Column(
        children: [
          SizedBox(
            width: 96,
            height: 82,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(left: 2, top: 12, child: _orb(58, a.soft)),
                Positioned(
                  right: 4,
                  bottom: 2,
                  child: _orb(
                    44,
                    Color.lerp(a.soft, const Color(0xFFFDF1E3), .45)!,
                  ),
                ),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Tokens.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Tokens.line),
                    boxShadow: Tokens.shadowMd,
                  ),
                  child: Icon(icon, color: a.color, size: 26),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Tokens.muted,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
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
