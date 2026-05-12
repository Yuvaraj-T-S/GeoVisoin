import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// DesignSystem — central token registry that mirrors the web CSS variables.
/// Every colour, gradient, and text style used in the app is defined here.
class DS {
  DS._();

  // ─── Colours ──────────────────────────────────────────────────────────────
  static const bgBase    = Color(0xFF050912);
  static const bgSurface = Color(0xFF0D1526);
  static const bgGlass   = Color(0xA60F1937); // rgba(15,25,55,0.65)
  static const bgGlassHover = Color(0xCC14234A);

  static const accent      = Color(0xFF4F8EF7);
  static const accentDark  = Color(0xFF2563EB);
  static const accentLight = Color(0xFF93C5FD);
  static const accentGlow  = Color(0x594F8EF7); // 35% opacity

  static const success     = Color(0xFF22C55E);
  static const successGlow = Color(0x4D22C55E);
  static const danger      = Color(0xFFEF4444);
  static const dangerGlow  = Color(0x4DEF4444);
  static const warning     = Color(0xFFF59E0B);

  static const textPrimary   = Color(0xFFF0F4FF);
  static const textSecondary = Color(0xFF8DA4C8);
  static const textMuted     = Color(0xFF4A5878);

  static const border       = Color(0x2E4F8EF7); // 18% opacity
  static const borderBright = Color(0x804F8EF7); // 50% opacity

  // ─── Gradients ────────────────────────────────────────────────────────────
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), accentLight, accent],
    stops: [0.0, 0.5, 1.0],
  );

  static const accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, accentDark],
  );

  static const progressGradient = LinearGradient(
    colors: [accent, accentLight],
  );

  static const bgRadial = RadialGradient(
    center: Alignment(-0.6, -0.4),
    radius: 1.2,
    colors: [Color(0x144F8EF7), Colors.transparent],
  );

  // ─── Radii ────────────────────────────────────────────────────────────────
  static const rSm = 8.0;
  static const rMd = 16.0;
  static const rLg = 24.0;
  static const rXl = 32.0;

  // ─── Shadows ──────────────────────────────────────────────────────────────
  static List<BoxShadow> glowBlue({double intensity = 1.0}) => [
    BoxShadow(
      color: Color.fromRGBO(79, 142, 247, 0.35 * intensity),
      blurRadius: 40 * intensity,
      spreadRadius: 0,
    ),
  ];

  static List<BoxShadow> glowSuccess = const [
    BoxShadow(color: Color(0x4D22C55E), blurRadius: 24, spreadRadius: 0),
  ];

  static List<BoxShadow> glowDanger = const [
    BoxShadow(color: Color(0x4DEF4444), blurRadius: 20, spreadRadius: 0),
  ];

  // ─── Typography ───────────────────────────────────────────────────────────
  static TextStyle get displayLg => GoogleFonts.inter(
    fontSize: 40,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.6,
    color: textPrimary,
    height: 1.1,
  );

  static TextStyle get displayMd => GoogleFonts.inter(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.0,
    color: textPrimary,
    height: 1.2,
  );

  static TextStyle get titleLg => GoogleFonts.inter(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: textPrimary,
  );

  static TextStyle get titleMd => GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: textPrimary,
  );

  static TextStyle get body => GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: textSecondary,
    height: 1.6,
  );

  static TextStyle get bodySm => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: textSecondary,
    height: 1.5,
  );

  static TextStyle get label => GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
    color: textSecondary,
  );

  static TextStyle get labelUpper => label.copyWith(
    letterSpacing: 1.2,
  );

  static TextStyle get scoreLg => GoogleFonts.inter(
    fontSize: 52,
    fontWeight: FontWeight.w800,
    letterSpacing: -2.0,
    height: 1.0,
  );

  static TextStyle get mono => GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: accent,
    letterSpacing: 0.4,
  );

  // ─── ThemeData ────────────────────────────────────────────────────────────
  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.dark(
      primary: accent,
      secondary: accentLight,
      surface: bgSurface,
      error: danger,
    ),
    scaffoldBackgroundColor: bgBase,
    textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: bgGlass,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: GoogleFonts.inter(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
    ),
  );
}
