import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const Color primaryPink = Color(0xFFF13E93);
  static const Color secondaryPink = Color(0xFFF891BB);
  static const Color accentYellow = Color(0xFFFAFFCB);
  static const Color rose = Color(0xFFF9D0CD);
  static const Color background = Color(0xFFFFF6FB);
  static const Color surface = Color(0xFFFFFBFD);
  static const Color ink = Color(0xFF3B2230);
  static const Color inkStrong = Color(0xFF4A1026);

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: primaryPink,
      onPrimary: Colors.white,
      primaryContainer: rose,
      onPrimaryContainer: inkStrong,
      secondary: secondaryPink,
      onSecondary: inkStrong,
      secondaryContainer: Color(0xFFFFE2EE),
      onSecondaryContainer: inkStrong,
      tertiary: accentYellow,
      onTertiary: Color(0xFF2B2B2B),
      tertiaryContainer: Color(0xFFFFF3B3),
      onTertiaryContainer: Color(0xFF2B2B2B),
      error: Color(0xFFD32F2F),
      onError: Colors.white,
      surface: surface,
      onSurface: ink,
      surfaceContainerHighest: Color(0xFFFFE8F2),
      onSurfaceVariant: Color(0xFF6A3C54),
      outline: Color(0xFFE5B2C8),
      shadow: Colors.black,
    );

    final textTheme = GoogleFonts.spaceGroteskTextTheme().copyWith(
      headlineLarge: GoogleFonts.spaceGrotesk(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      headlineMedium: GoogleFonts.spaceGrotesk(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleLarge: GoogleFonts.spaceGrotesk(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleMedium: GoogleFonts.spaceGrotesk(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyLarge: GoogleFonts.spaceGrotesk(
        fontSize: 16,
        color: ink,
      ),
      bodyMedium: GoogleFonts.spaceGrotesk(
        fontSize: 14,
        color: ink,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: const IconThemeData(color: ink),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFFFEEF5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5B2C8)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5B2C8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryPink, width: 1.5),
        ),
        labelStyle: const TextStyle(color: Color(0xFF6A3C54)),
        hintStyle: const TextStyle(color: Color(0xFF9B6C83)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: Color(0xFFFFD6E6),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
