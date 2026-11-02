import 'package:flutter/material.dart';

/// Design tokens repris de l'app desktop (frontend/src/styles.css).
/// Thème clair uniquement, six accents pastel.
class Tokens {
  static const bg = Color(0xFFFBFAF8);
  static const sidebar = Color(0xFFF5F3EF);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSoft = Color(0xFFF8F7F4);
  static const surfaceMuted = Color(0xFFF1EFEB);
  static const line = Color(0xFFEAE7E1);
  static const lineStrong = Color(0xFFDDD9D2);
  static const text = Color(0xFF26242A);
  static const textSoft = Color(0xFF56535B);
  static const muted = Color(0xFF8F8B92);
  static const muted2 = Color(0xFFB4B0B6);
  static const danger = Color(0xFFC6546C);
  static const dangerSoft = Color(0xFFFBEAEE);
  static const success = Color(0xFF3D9873);
  static const successSoft = Color(0xFFE7F5EE);
  static const checkBorder = Color(0xFFD5D0C9);

  static const radius = 16.0;
  static const radiusSm = 11.0;
  static const radiusXs = 8.0;

  static const shadowSm = [
    BoxShadow(color: Color(0x052C2721), offset: Offset(0, 1), blurRadius: 1),
  ];
  static const shadowMd = [
    BoxShadow(
      color: Color(0x242C2721),
      offset: Offset(0, 6),
      blurRadius: 16,
      spreadRadius: -12,
    ),
  ];
}

class Accent {
  final String id;
  final String label;
  final Color color;
  final Color strong;
  final Color soft;
  final Color tint;
  final Color ring;
  const Accent(
    this.id,
    this.label,
    this.color,
    this.strong,
    this.soft,
    this.tint,
    this.ring,
  );
}

const accents = <Accent>[
  Accent(
    'lavande',
    'Lavande',
    Color(0xFF7B6CF0),
    Color(0xFF6250DF),
    Color(0xFFECE8FF),
    Color(0xFFF7F5FF),
    Color(0x387B6CF0),
  ),
  Accent(
    'menthe',
    'Menthe',
    Color(0xFF4AA985),
    Color(0xFF328C6C),
    Color(0xFFE3F4EC),
    Color(0xFFF3FAF7),
    Color(0x384AA985),
  ),
  Accent(
    'ciel',
    'Ciel',
    Color(0xFF559FE0),
    Color(0xFF3A83C2),
    Color(0xFFE6F1FB),
    Color(0xFFF4F9FE),
    Color(0x38559FE0),
  ),
  Accent(
    'peche',
    'Pêche',
    Color(0xFFEA8A62),
    Color(0xFFD26C43),
    Color(0xFFFCEEE7),
    Color(0xFFFDF7F3),
    Color(0x38EA8A62),
  ),
  Accent(
    'rose',
    'Rose',
    Color(0xFFDD7BA2),
    Color(0xFFC65D89),
    Color(0xFFFBE9F0),
    Color(0xFFFDF5F8),
    Color(0x38DD7BA2),
  ),
  Accent(
    'beurre',
    'Beurre',
    Color(0xFFD3A640),
    Color(0xFFB5871F),
    Color(0xFFF9F1DA),
    Color(0xFFFDFAF0),
    Color(0x3DD3A640),
  ),
];

Accent accentById(String id) =>
    accents.firstWhere((a) => a.id == id, orElse: () => accents.first);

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
  final Accent accent;
  const Palette(this.accent);

  @override
  Palette copyWith({Accent? accent}) => Palette(accent ?? this.accent);

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) =>
      t < 0.5 ? this : (other as Palette);
}

extension PaletteContext on BuildContext {
  Accent get accent => Theme.of(this).extension<Palette>()!.accent;
}

ThemeData buildTheme(Accent a) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.light(
      primary: a.color,
      onPrimary: Colors.white,
      secondary: a.strong,
      surface: Tokens.surface,
      onSurface: Tokens.text,
      error: Tokens.danger,
      outline: Tokens.lineStrong,
    ),
    scaffoldBackgroundColor: Tokens.bg,
    splashFactory: InkRipple.splashFactory,
  );
  final text = base.textTheme.apply(
    fontFamily: 'Inter',
    bodyColor: Tokens.text,
    displayColor: Tokens.text,
  );
  return base.copyWith(
    textTheme: text,
    extensions: [Palette(a)],
    dividerColor: Tokens.line,
    appBarTheme: const AppBarTheme(
      backgroundColor: Tokens.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Tokens.sidebar,
      surfaceTintColor: Colors.transparent,
      indicatorColor: a.soft,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Inter',
          fontSize: 11.5,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? a.strong : Tokens.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? a.strong : Tokens.muted,
          size: 22,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Tokens.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: const TextStyle(color: Tokens.muted2),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Tokens.lineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Tokens.lineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: a.color, width: 1.5),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? a.color : Tokens.lineStrong,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Tokens.text,
      contentTextStyle: const TextStyle(
        fontFamily: 'Inter',
        color: Colors.white,
        fontSize: 13,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
