import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

/// DayBook's colours: a near-black background with a soft green glow,
/// dark cards, light text, and lime for the main actions and money coming in.
@immutable
class DayBookColors extends ThemeExtension<DayBookColors> {
  const DayBookColors({
    required this.background,
    required this.card,
    required this.line,
    required this.soft,
    required this.ink,
    required this.muted,
    required this.green,
    required this.greenSoft,
    required this.coral,
    required this.coralSoft,
    required this.amber,
    required this.amberSoft,
    required this.blue,
    required this.stone,
    required this.accent,
    required this.onAccent,
  });

  final Color background;
  final Color card;
  final Color line; // card borders
  final Color soft; // raised surfaces inside cards, empty bars
  final Color ink; // main text
  final Color muted; // secondary text
  final Color green; // money coming in, done
  final Color greenSoft;
  final Color coral; // money going out, overdue
  final Color coralSoft;
  final Color amber;
  final Color amberSoft;
  final Color blue; // a second green, used for icons and charts
  final Color stone;
  final Color accent; // lime: main buttons, selected things
  final Color onAccent; // text on lime

  /// Text drawn on top of [ink] (the white selected tab pill).
  Color get onInk => background;

  /// The DayBook dark theme, the same on every phone.
  static const dark = DayBookColors(
    background: Color(0xFF0C0D0A),
    card: Color(0xFF1A1C17),
    line: Color(0xFF2C3027),
    soft: Color(0xFF23261F),
    ink: Color(0xFFF3F5EE),
    muted: Color(0xFF8E9585),
    green: Color(0xFFC5F26B),
    greenSoft: Color(0xFF2B3520),
    coral: Color(0xFFFF7A66),
    coralSoft: Color(0xFF3A2420),
    amber: Color(0xFFF5C443),
    amberSoft: Color(0xFF3A3219),
    blue: Color(0xFF8FD16A),
    stone: Color(0xFF5F6657),
    accent: Color(0xFFC5F26B),
    onAccent: Color(0xFF0E120A),
  );

  /// The balance card gradient (lime to deep green).
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFB9EC62), Color(0xFF6CBF3A), Color(0xFF2F6E1E)],
  );

  /// The "most urgent" task card.
  static const focusGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2B3A1E), Color(0xFF151912)],
  );

  /// Chart colours for spending categories, in a fixed order.
  List<Color> get series => [green, blue, amber, coral, stone];

  @override
  DayBookColors copyWith() => this;

  @override
  DayBookColors lerp(DayBookColors? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension DayBookTheme on BuildContext {
  DayBookColors get nb => Theme.of(this).extension<DayBookColors>()!;
}

/// The soft green light behind every screen, like a glow from the top.
class GlowBackground extends StatelessWidget {
  const GlowBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: context.nb.background),
      child: Stack(children: [
        Positioned(
          top: -230,
          left: -80,
          child: IgnorePointer(
            child: Container(
              width: 460,
              height: 460,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Color(0x618DD64A),
                  Color(0x264E9A2E),
                  Color(0x000C0D0A),
                ], stops: [0, 0.45, 1]),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ]),
    );
  }
}

class AppTheme {
  AppTheme._();

  /// DayBook always uses its own dark green colours, whatever the phone's setting.
  static ThemeData dark() => _build(Brightness.dark, DayBookColors.dark);

  static ThemeData _build(Brightness brightness, DayBookColors c) {
    final scheme = ColorScheme.fromSeed(seedColor: c.accent, brightness: brightness).copyWith(
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.accent,
      onSecondary: c.onAccent,
      surface: c.background,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      surfaceContainerLowest: c.card,
      surfaceContainerLow: c.card,
      surfaceContainer: c.card,
      surfaceContainerHigh: c.soft,
      surfaceContainerHighest: c.soft,
      outline: c.muted,
      outlineVariant: c.line,
      error: c.coral,
    );
    final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(99));
    final base = ThemeData(brightness: brightness, colorScheme: scheme, fontFamily: 'Poppins');
    final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink);

    return base.copyWith(
      extensions: [c],
      scaffoldBackgroundColor: c.background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22), side: BorderSide(color: c.line)),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          disabledBackgroundColor: c.soft,
          disabledForegroundColor: c.muted,
          shape: pill,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          backgroundColor: c.soft,
          side: BorderSide(color: c.line),
          shape: pill,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.accent, shape: pill),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.ink)),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.accent : c.card),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.onAccent : c.muted),
          side: WidgetStatePropertyAll(BorderSide(color: c.line)),
          shape: WidgetStatePropertyAll(pill),
          textStyle: const WidgetStatePropertyAll(
              TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.card,
        selectedColor: c.accent,
        side: BorderSide(color: c.line),
        shape: pill,
        labelStyle: TextStyle(color: c.ink, fontWeight: FontWeight.w500),
        secondaryLabelStyle: TextStyle(color: c.onAccent, fontWeight: FontWeight.w600),
        checkmarkColor: c.onAccent,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.card,
        hintStyle: TextStyle(color: c.muted),
        labelStyle: TextStyle(color: c.muted),
        floatingLabelStyle: TextStyle(color: c.accent),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.accent, width: 1.4)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.3),
        selectionHandleColor: c.accent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: c.stone,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: c.soft,
        headerForegroundColor: c.ink,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: c.card,
        dialBackgroundColor: c.soft,
        hourMinuteColor: c.soft,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(fontFamily: 'Poppins', color: c.onInk),
        actionTextColor: c.onInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        side: BorderSide(color: c.stone, width: 2),
        checkColor: WidgetStatePropertyAll(c.onAccent),
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.accent : Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent, linearTrackColor: c.soft),
      popupMenuTheme: PopupMenuThemeData(
        color: c.soft,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(fontFamily: 'Poppins', color: c.ink),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.line)),
      ),
    );
  }
}

/// Spacing on a 4-point grid.
class Gap {
  Gap._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
}

/// Small caption above a section, like "TODAY".
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 12.5, color: context.nb.muted, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4),
      child: Row(children: [
        Expanded(child: Text(text, style: style)),
        if (trailing != null) Text(trailing!, style: style),
      ]),
    );
  }
}

/// A big screen title with optional buttons on the right.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null)
                  Text(subtitle!, style: TextStyle(fontSize: 13, color: context.nb.muted)),
                Text(title,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, height: 1.25)),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Round icon on a soft colour, used in lists.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.color, required this.background});

  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: color, size: 21),
    );
  }
}
