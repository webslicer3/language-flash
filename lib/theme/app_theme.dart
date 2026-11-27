import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'page_transitions.dart';

/// Central design system for LanguageFlash.
///
/// All screens should pull colors from `Theme.of(context).colorScheme` and
/// the constants below instead of hardcoding `Colors.*`.
class AppTheme {
  AppTheme._();

  // Brand palette
  static const Color indigo = Color(0xFF4F46E5); // primary
  static const Color indigoDark = Color(0xFF3730A3);
  static const Color amber = Color(0xFFF59E0B); // streaks / highlights
  static const Color mint = Color(0xFF10B981); // success / "easy"
  static const Color coral = Color(0xFFEF4444); // errors / "hard"
  static const Color surfaceTint = Color(0xFFF7F7FB); // app background
  static const Color indigoLight = Color(0xFFEEF2FF); // subtle fills / chips
  static const Color indigoMid = Color(0xFFC7D2FE); // borders / accents
  static const Color ink = Color(0xFF1E1B33); // headings
  static const Color inkMuted = Color(0xFF6E6C80); // secondary text
  static const Color mintLight = Color(0xFFE7F8F2);
  static const Color mintMid = Color(0xFF6EE7B7);
  static const Color mintDark = Color(0xFF047857);
  static const Color coralLight = Color(0xFFFDEBEB);
  static const Color coralMid = Color(0xFFFCA5A5);
  static const Color coralDark = Color(0xFFB91C1C);
  static const Color amberDark = Color(0xFFB45309);

  // Elevation scale (use these instead of ad-hoc boxShadows)
  /// Resting surfaces: rows, section cards.
  static const List<BoxShadow> shadowSoft = [
    BoxShadow(color: Color(0x0F1E1B33), blurRadius: 12, offset: Offset(0, 3)),
    BoxShadow(color: Color(0x0A1E1B33), blurRadius: 2, offset: Offset(0, 1)),
  ];

  /// Raised surfaces: flashcards, docked action trays.
  static const List<BoxShadow> shadowLifted = [
    BoxShadow(color: Color(0x1F1E1B33), blurRadius: 28, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x0F1E1B33), blurRadius: 6, offset: Offset(0, 2)),
  ];

  /// Hairline used to separate docked zones (headers, trays).
  static const Color hairline = Color(0x141E1B33);

  static ColorScheme get _scheme => ColorScheme.fromSeed(
        seedColor: indigo,
        brightness: Brightness.light,
        primary: indigo,
        secondary: amber,
        tertiary: mint,
        error: coral,
        surface: Colors.white,
      );

  static ThemeData get light {
    final scheme = _scheme;
    final baseText = GoogleFonts.interTextTheme();
    final display = GoogleFonts.plusJakartaSans(
      fontWeight: FontWeight.w700,
      color: const Color(0xFF1E1B33),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surfaceTint,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: SharedAxisPageTransitionsBuilder(),
          TargetPlatform.macOS: SharedAxisPageTransitionsBuilder(),
          TargetPlatform.windows: SharedAxisPageTransitionsBuilder(),
          TargetPlatform.linux: SharedAxisPageTransitionsBuilder(),
        },
      ),
      textTheme: baseText.copyWith(
        displayLarge: display.copyWith(fontSize: 40),
        displayMedium: display.copyWith(fontSize: 32),
        displaySmall: display.copyWith(fontSize: 26),
        headlineLarge: display.copyWith(fontSize: 24),
        headlineMedium: display.copyWith(fontSize: 21),
        headlineSmall: display.copyWith(fontSize: 18),
        titleLarge: display.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceTint,
        foregroundColor: const Color(0xFF1E1B33),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        titleTextStyle: display.copyWith(fontSize: 20),
        iconTheme: const IconThemeData(color: Color(0xFF1E1B33)),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.black.withOpacity(0.06)),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: indigo,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: indigo,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: indigo,
          side: const BorderSide(color: indigo),
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: indigo),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withOpacity(0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withOpacity(0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: indigo, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: indigo.withOpacity(0.12),
        labelTextStyle: WidgetStatePropertyAll(
          GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: indigo,
        unselectedItemColor: Color(0xFF8B8A99),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: indigo,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: indigo),
      dividerTheme: DividerThemeData(color: Colors.black.withOpacity(0.06)),
    );
  }
}
