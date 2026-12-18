import 'package:material_ui/material_ui.dart';

/// DayBook's colours: warm paper background, white cards, dark ink,
/// green for money coming in, coral for money going out, amber for the + button.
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
  });

  final Color background;
  final Color card;
  final Color line; // card borders
  final Color soft; // dividers, empty bars
  final Color ink; // main text, dark buttons
  final Color muted; // secondary text
  final Color green;
  final Color greenSoft;
  final Color coral;
  final Color coralSoft;
  final Color amber;
  final Color amberSoft;
  final Color blue;
  final Color stone;

  /// Text drawn on top of [ink] (dark buttons, your chat bubbles).
  Color get onInk => background;

  /// Colours taken from the DayBook logo: navy ink, logo blue, money green, coin gold.
  static const light = DayBookColors(
    background: Color(0xFFF4F6FB),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFE3E8F2),
    soft: Color(0xFFEDF1F7),
    ink: Color(0xFF0F1F44),
    muted: Color(0xFF6B7590),
    green: Color(0xFF17924A),
    greenSoft: Color(0xFFE2F4E8),
    coral: Color(0xFFE0533D),
    coralSoft: Color(0xFFFCE8E4),
    amber: Color(0xFFF5B21B),
    amberSoft: Color(0xFFFFF3D3),
    blue: Color(0xFF2563EB),
    stone: Color(0xFFB5BDD0),
  );

  /// The hero card gradient (navy to logo blue).
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0F1F44), Color(0xFF1B3F94), Color(0xFF2563EB)],
  );

  /// Chart colours for spending categories, in a fixed order.
  List<Color> get series => [blue, green, amber, coral, stone];

  @override
  DayBookColors copyWith() => this;

  @override
  DayBookColors lerp(DayBookColors? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension DayBookTheme on BuildContext {
  DayBookColors get nb => Theme.of(this).extension<DayBookColors>()!;
}

class AppTheme {
  AppTheme._();

  /// DayBook always uses its light colours, even when the phone is in dark mode.
  static ThemeData light() => _build(Brightness.light, DayBookColors.light);

  static ThemeData _build(Brightness brightness, DayBookColors c) {
    final scheme = ColorScheme.fromSeed(seedColor: c.green, brightness: brightness).copyWith(
      primary: c.ink,
      onPrimary: c.onInk,
      secondary: c.amber,
      onSecondary: const Color(0xFF1E1C19),
      surface: c.background,
      onSurface: c.ink,
      surfaceContainerLowest: c.card,
      surfaceContainerLow: c.card,
      surfaceContainer: c.card,
      surfaceContainerHigh: c.card,
      surfaceContainerHighest: c.soft,
      outline: c.muted,
      outlineVariant: c.line,
      error: c.coral,
    );
    final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(99));
    final base = ThemeData(brightness: brightness, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink);

    return base.copyWith(
      extensions: [c],
      scaffoldBackgroundColor: c.background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20), side: BorderSide(color: c.line)),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: c.soft, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.ink,
          foregroundColor: c.onInk,
          shape: pill,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          backgroundColor: c.card,
          side: BorderSide(color: c.line),
          shape: pill,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.ink, shape: pill),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.ink : c.card),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? c.onInk : c.muted),
          side: WidgetStatePropertyAll(BorderSide(color: c.line)),
          shape: WidgetStatePropertyAll(pill),
          textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.card,
        selectedColor: c.ink,
        side: BorderSide(color: c.line),
        shape: pill,
        labelStyle: TextStyle(color: c.ink, fontWeight: FontWeight.w500),
        secondaryLabelStyle: TextStyle(color: c.onInk, fontWeight: FontWeight.w600),
        checkmarkColor: c.onInk,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.card,
        hintStyle: TextStyle(color: c.muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c.ink, width: 1.4)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: c.stone,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(color: c.onInk),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        side: BorderSide(color: c.stone, width: 2),
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.green : Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.amber),
      popupMenuTheme: PopupMenuThemeData(
        color: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.25)),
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
