import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The app's colours, the same as the old app: navy brand bar, steel-blue actions,
/// screw-head gold, on a cool steel background. A dark set follows the phone's setting.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.zebra,
    required this.line,
    required this.lineSoft,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.bar,
    required this.barMuted,
    required this.press,
    required this.dirty,
    required this.ok,
    required this.warn,
    required this.warnBg,
    required this.danger,
    required this.wa,
    required this.goldInk,
    required this.swatchRing,
  });

  final bool dark;
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color zebra;
  final Color line;
  final Color lineSoft;
  final Color text;
  final Color muted;
  final Color accent;
  final Color onAccent;
  final Color bar;
  final Color barMuted;
  final Color press;
  final Color dirty;
  final Color ok;
  final Color warn;
  final Color warnBg;
  final Color danger;
  final Color wa;
  final Color goldInk;
  final Color swatchRing;

  static const navy = Color(0xFF15304B);
  static const gold = Color(0xFFB4976D);
  static const white = Color(0xFFFFFFFF);

  static const light = Palette(
    dark: false,
    bg: Color(0xFFECF0F4),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF4F7FA),
    zebra: Color(0xFFF8FAFC),
    line: Color(0xFFD6DEE7),
    lineSoft: Color(0xFFE6EBF1),
    text: Color(0xFF12233A),
    muted: Color(0xFF586A7E),
    accent: Color(0xFF1F4A73),
    onAccent: Color(0xFFFFFFFF),
    bar: Color(0xFF15304B),
    barMuted: Color(0xFFA9BACB),
    press: Color(0xFFE3EAF2),
    dirty: Color(0xFFFBF3E3),
    ok: Color(0xFF23774A),
    warn: Color(0xFF9A5B08),
    warnBg: Color(0xFFFFF5E4),
    danger: Color(0xFFB3261E),
    wa: Color(0xFF1E8C4C),
    goldInk: Color(0xFF86673A),
    swatchRing: Color(0x00000000),
  );

  static const darkSet = Palette(
    dark: true,
    bg: Color(0xFF0A131E),
    surface: Color(0xFF111F30),
    surface2: Color(0xFF16273B),
    zebra: Color(0xFF13233A),
    line: Color(0xFF24384F),
    lineSoft: Color(0xFF1C2F45),
    text: Color(0xFFE5ECF4),
    muted: Color(0xFF93A4B8),
    accent: Color(0xFF86B6E6),
    onAccent: Color(0xFF0A131E),
    bar: Color(0xFF0E2135),
    barMuted: Color(0xFF8FA3B8),
    press: Color(0xFF1D3149),
    dirty: Color(0xFF33291A),
    ok: Color(0xFF6CC596),
    warn: Color(0xFFE6B35C),
    warnBg: Color(0xFF2E2414),
    danger: Color(0xFFF08A82),
    wa: Color(0xFF2AA862),
    goldInk: Color(0xFFD7BA8A),
    swatchRing: Color(0x47FFFFFF),
  );

  /// [a] mixed into the surface, like CSS color-mix: [amount] of a.
  Color mix(Color a, double amount) => Color.lerp(surface, a, amount)!;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(covariant Palette? other, double t) => t < 0.5 || other == null ? this : other;
}

extension PaletteOf on BuildContext {
  Palette get pal => Theme.of(this).extension<Palette>() ?? Palette.light;
}

/// Montserrat, for headings, sizes and rates; Gujarati letters come from Noto Sans Gujarati.
TextStyle display(double size, FontWeight weight, Color color, {double spacing = 0, double height = 1.2}) => TextStyle(
  fontFamily: 'Montserrat',
  fontFamilyFallback: const ['NotoSansGujarati'],
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: spacing,
  height: height,
);

/// The phone's own font, for ordinary text.
TextStyle body(double size, Color color, {FontWeight weight = FontWeight.w400, double height = 1.4}) => TextStyle(
  fontFamilyFallback: const ['NotoSansGujarati'],
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

/// Small capital labels ("RATES FOR"). Gujarati has no capitals, so it gets no spacing and a bigger size instead.
TextStyle eyebrow(Color color, {required bool gu, double size = 11, double spacing = 1.5}) =>
    display(gu ? size + 1.5 : size, FontWeight.w700, color, spacing: gu ? 0 : spacing);

/// Uppercases a label unless it is Gujarati.
String caps(String s, bool gu) => gu ? s : s.toUpperCase();

/// White status bar icons over the navy bar.
const SystemUiOverlayStyle barOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);

ThemeData buildTheme(Palette p) {
  final scheme = ColorScheme(
    brightness: p.dark ? Brightness.dark : Brightness.light,
    primary: p.accent,
    onPrimary: p.onAccent,
    primaryContainer: p.mix(p.accent, 0.12),
    onPrimaryContainer: p.text,
    secondary: Palette.gold,
    onSecondary: Palette.navy,
    secondaryContainer: p.mix(Palette.gold, 0.15),
    onSecondaryContainer: p.text,
    tertiary: p.ok,
    onTertiary: Palette.white,
    error: p.danger,
    onError: Palette.white,
    errorContainer: p.mix(p.danger, 0.12),
    onErrorContainer: p.danger,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface2,
    surfaceContainerHigh: p.surface2,
    surfaceContainerHighest: p.surface2,
    outline: p.line,
    outlineVariant: p.lineSoft,
    shadow: const Color(0xFF000000),
    inverseSurface: const Color(0xFF12233A),
    onInverseSurface: Palette.white,
    inversePrimary: Palette.gold,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  const radius = BorderRadius.all(Radius.circular(11));
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: c, width: w),
  );
  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    extensions: [p],
    dividerTheme: DividerThemeData(color: p.lineSoft, thickness: 1, space: 1),
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.accent, selectionHandleColor: p.accent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      hintStyle: body(16, p.muted),
      border: border(p.line),
      enabledBorder: border(p.line),
      focusedBorder: border(p.accent, 2),
      errorBorder: border(p.danger),
      focusedErrorBorder: border(p.danger, 2),
      disabledBorder: border(p.lineSoft),
    ),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide(color: p.muted, width: 1.6),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))),
    ),
    datePickerTheme: DatePickerThemeData(backgroundColor: p.surface, headerBackgroundColor: p.bar, headerForegroundColor: Palette.white),
  );
}

/// Status bar icons: dark over the white editors, light over dark backgrounds.
class StatusBarIcons extends StatelessWidget {
  const StatusBarIcons({super.key, required this.light, required this.child});

  final bool light;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: light ? Brightness.light : Brightness.dark,
        statusBarBrightness: light ? Brightness.dark : Brightness.light,
      ),
      child: child,
    );
  }
}
