import 'package:flutter/material.dart';

import 'themes.dart';

export 'themes.dart';

/// Design tokens repris de l'app desktop (frontend/src/styles.css) : la fenêtre
/// grise (« chrome »), les panneaux blancs arrondis posés dessus, et des accents
/// pastel. Les rayons sont fixes, les couleurs viennent du thème choisi.
class Tokens {
  static const panelRadius = 12.0;
  static const radius = 16.0;
  static const radiusSm = 11.0;
  static const radiusXs = 8.0;
}

Color _mix(Color color, int percent, Color base) =>
    Color.lerp(base, color, percent / 100)!;

class Accent {
  final String id, label;

  /// Pastel : repères, bordures, pastilles.
  final Color color;

  /// Texte sur fond neutre ou « soft ».
  final Color strong;
  final Color soft, tint, ring;

  /// Aplats portant du texte ou une icône (bouton principal, case cochée).
  final Color fill, onAccent;
  const Accent(
    this.id,
    this.label, {
    required this.color,
    required this.strong,
    required this.soft,
    required this.tint,
    required this.ring,
    required this.fill,
    this.onAccent = Colors.white,
  });

  /// En sombre, les teintes douces dérivent de la surface, et le pastel, clair
  /// sur fond sombre, sert d'aplat avec un texte presque noir.
  Accent dark(Color surface, [Color ink = const Color(0xFF16151A)]) => Accent(
    id,
    label,
    color: color,
    strong: _mix(color, 72, Colors.white),
    soft: _mix(color, 24, surface),
    tint: _mix(color, 10, surface),
    ring: color.withValues(alpha: .40),
    fill: color,
    onAccent: ink,
  );
}

const accents = <Accent>[
  Accent(
    'lavande',
    'Lavande',
    color: Color(0xFF7B6CF0),
    strong: Color(0xFF6250DF),
    soft: Color(0xFFECE8FF),
    tint: Color(0xFFF7F5FF),
    ring: Color(0x387B6CF0),
    fill: Color(0xFF6F5EEF),
  ),
  Accent(
    'menthe',
    'Menthe',
    color: Color(0xFF4AA985),
    strong: Color(0xFF2B775C),
    soft: Color(0xFFE3F4EC),
    tint: Color(0xFFF3FAF7),
    ring: Color(0x384AA985),
    fill: Color(0xFF398266),
  ),
  Accent(
    'ciel',
    'Ciel',
    color: Color(0xFF559FE0),
    strong: Color(0xFF316FA5),
    soft: Color(0xFFE6F1FB),
    tint: Color(0xFFF4F9FE),
    ring: Color(0x38559FE0),
    fill: Color(0xFF2378C2),
  ),
  Accent(
    'peche',
    'Pêche',
    color: Color(0xFFEA8A62),
    strong: Color(0xFFAE502A),
    soft: Color(0xFFFCEEE7),
    tint: Color(0xFFFDF7F3),
    ring: Color(0x38EA8A62),
    fill: Color(0xFFC64D1B),
  ),
  Accent(
    'rose',
    'Rose',
    color: Color(0xFFDD7BA2),
    strong: Color(0xFFB33F70),
    soft: Color(0xFFFBE9F0),
    tint: Color(0xFFFDF5F8),
    ring: Color(0x38DD7BA2),
    fill: Color(0xFFCD3E77),
  ),
  Accent(
    'beurre',
    'Beurre',
    color: Color(0xFFD3A640),
    strong: Color(0xFF896718),
    soft: Color(0xFFF9F1DA),
    tint: Color(0xFFFDFAF0),
    ring: Color(0x3DD3A640),
    fill: Color(0xFF916F21),
  ),
];

/// Accent « Du thème » (themeAccentVariables() du desktop).
Accent themeAccent(VerkTheme t) {
  final a = t.accent;
  if (t.dark) {
    return Accent(
      'theme',
      'Du thème',
      color: a,
      strong: a,
      soft: a,
      tint: a,
      ring: a,
      fill: a,
    ).dark(t.surface, const Color(0xFF121216));
  }
  return Accent(
    'theme',
    'Du thème',
    color: a,
    strong: _mix(a, 78, Colors.black),
    soft: _mix(a, 15, t.surface),
    tint: _mix(a, 6, t.surface),
    ring: a.withValues(alpha: .24),
    fill: _mix(a, 90, Colors.black),
  );
}

Accent resolveAccent(String id, VerkTheme theme) {
  if (id == 'theme') return themeAccent(theme);
  final a = accents.firstWhere((a) => a.id == id, orElse: () => accents.first);
  return theme.dark ? a.dark(theme.surface) : a;
}

/// Couleurs des profils (mêmes six teintes que les accents).
const profileColors = [
  Color(0xFF7B6CF0),
  Color(0xFF4AA985),
  Color(0xFF559FE0),
  Color(0xFFEA8A62),
  Color(0xFFDD7BA2),
  Color(0xFFD3A640),
];

class Palette extends ThemeExtension<Palette> {
  final VerkTheme theme;
  final Accent accent;
  const Palette(this.theme, this.accent);

  Color get chrome => theme.chrome;
  Color get chromeActive => _mix(theme.text, 11, theme.chrome);
  Color get bg => theme.bg;
  Color get surface => theme.surface;
  Color get surfaceSoft => theme.surfaceSoft;
  Color get surfaceMuted => theme.surfaceMuted;
  Color get line => theme.line;
  Color get lineStrong => theme.lineStrong;
  Color get text => theme.text;
  Color get textSoft => theme.textSoft;
  Color get muted => theme.muted;
  Color get muted2 => theme.muted2;
  Color get danger => theme.danger;
  Color get success => theme.success;

  // Les thèmes « Verk » ont des tons réglés à la main dans styles.css.
  Color get dangerSoft => switch (theme.id) {
    'verk-light' => const Color(0xFFFBEAEE),
    'verk-dark' => const Color(0xFF3A2329),
    _ => _mix(theme.danger, 14, theme.surface),
  };
  Color get controlBorder => switch (theme.id) {
    'verk-light' => const Color(0xFFD5D0C9),
    'verk-dark' => const Color(0xFF55525C),
    _ => _mix(theme.text, 24, theme.bg),
  };
  Color get strike => switch (theme.id) {
    'verk-light' => const Color(0xFFCBC6BF),
    'verk-dark' => const Color(0xFF5D5A64),
    _ => _mix(theme.text, 30, theme.bg),
  };

  List<BoxShadow> get panelShadow => theme.dark
      ? const [
          BoxShadow(color: Color(0x0DFFFFFF), spreadRadius: 1),
          BoxShadow(
            color: Color(0x66000000),
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ]
      : const [
          BoxShadow(color: Color(0x0C141218), spreadRadius: 1),
          BoxShadow(
            color: Color(0x0D141218),
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ];

  @override
  Palette copyWith({VerkTheme? theme, Accent? accent}) =>
      Palette(theme ?? this.theme, accent ?? this.accent);

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) =>
      t < 0.5 || other is! Palette ? this : other;
}

extension PaletteContext on BuildContext {
  Palette get colors => Theme.of(this).extension<Palette>()!;
  Accent get accent => colors.accent;
}

ThemeData buildTheme(VerkTheme theme, String accentId) {
  final a = resolveAccent(accentId, theme);
  final c = Palette(theme, a);
  final brightness = theme.dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: a.color,
          brightness: brightness,
        ).copyWith(
          primary: a.fill,
          onPrimary: a.onAccent,
          primaryContainer: a.soft,
          onPrimaryContainer: a.strong,
          secondary: a.strong,
          surface: c.surface,
          onSurface: c.text,
          onSurfaceVariant: c.muted,
          surfaceContainerLow: c.surface,
          surfaceContainer: c.surface,
          surfaceContainerHigh: c.surface,
          surfaceContainerHighest: c.surfaceMuted,
          error: c.danger,
          outline: c.lineStrong,
          outlineVariant: c.line,
        ),
    scaffoldBackgroundColor: c.chrome,
    fontFamily: 'Inter',
    splashFactory: InkRipple.splashFactory,
  );
  final text = base.textTheme.apply(
    fontFamily: 'Inter',
    bodyColor: c.text,
    displayColor: c.text,
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    textTheme: text,
    extensions: [c],
    dividerColor: c.line,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: a.color,
      selectionColor: a.soft,
      selectionHandleColor: a.color,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.chrome,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.chromeActive,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.radiusXs),
      ),
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Inter',
          fontSize: 11.5,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? c.text : c.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? c.text : c.muted,
          size: 21,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: TextStyle(color: c.muted2),
      border: border(c.lineStrong),
      enabledBorder: border(c.lineStrong),
      focusedBorder: border(a.color, 1.5),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? a.onAccent : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? a.fill : c.lineStrong,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.panelRadius),
        side: BorderSide(color: c.lineStrong),
      ),
      textStyle: TextStyle(fontFamily: 'Inter', fontSize: 13, color: c.text),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.radius),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.text,
      contentTextStyle: TextStyle(
        fontFamily: 'Inter',
        color: c.bg,
        fontSize: 13,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.panelRadius),
      ),
    ),
  );
}
