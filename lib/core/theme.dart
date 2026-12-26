import 'package:material_ui/material_ui.dart';

/// Token warna KOPEX STORE. Kontras teks sudah memenuhi WCAG AA.
abstract final class AppColors {
  static const Color surface = Color(0xFFFAFAF8);
  static const Color card = Color(0xFFF1F1EE);
  static const Color navBar = Color(0xFF141413);

  static const Color inkPrimary = Color(0xFF141413);
  static const Color inkSecondary = Color(0xFF4A4A46);
  static const Color inkMuted = Color(0xFF5E5E59);
  static const Color inkOnDarkMuted = Color(0xFFBFBFB8);

  static const Color accent = Color(0xFF8B3A2B);
  static const Color error = Color(0xFF9A2222);

  static const Color borderHairline = Color(0xFFD4D4CE);
  static const Color borderControl = Color(0xFF767670);
}

/// Tema Material 3 KOPEX STORE: Instrument Serif untuk judul, Plus Jakarta Sans
/// untuk teks antarmuka dan angka (tabular figures).
abstract final class AppTheme {
  static const String _serif = 'InstrumentSerif';
  static const String _sans = 'PlusJakartaSans';

  static ThemeData get light {
    final ColorScheme colors = ColorScheme.light(
      primary: AppColors.accent,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFF3DED8),
      onPrimaryContainer: AppColors.accent,
      secondary: AppColors.accent,
      onSecondary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.inkPrimary,
      surfaceContainerHighest: AppColors.card,
      onSurfaceVariant: AppColors.inkSecondary,
      outline: AppColors.borderControl,
      outlineVariant: AppColors.borderHairline,
      error: AppColors.error,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: AppColors.surface,
      fontFamily: _sans,
      textTheme: _textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: _serif,
          fontSize: 24,
          color: AppColors.inkPrimary,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.borderHairline,
          minimumSize: const Size(double.infinity, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: _sans,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accent,
          minimumSize: const Size(88, 44),
          side: const BorderSide(color: AppColors.borderControl),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: _sans,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          minimumSize: const Size(64, 44),
          textStyle: const TextStyle(fontFamily: _sans, fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        hintStyle: const TextStyle(
          fontFamily: _sans,
          fontSize: 14,
          color: AppColors.inkMuted,
        ),
        border: _inputBorder(AppColors.borderHairline),
        enabledBorder: _inputBorder(AppColors.borderHairline),
        focusedBorder: _inputBorder(AppColors.accent, width: 1.5),
        errorBorder: _inputBorder(AppColors.error),
        focusedErrorBorder: _inputBorder(AppColors.error, width: 1.5),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.navBar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: AppColors.accent.withValues(alpha: 0.35),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          final bool selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? Colors.white : AppColors.inkOnDarkMuted,
            size: 22,
          );
        }),
        labelTextStyle:
            WidgetStateProperty.resolveWith<TextStyle>((states) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: _sans,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? Colors.white : AppColors.inkOnDarkMuted,
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderHairline,
        space: 1,
        thickness: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
        linearTrackColor: AppColors.card,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.navBar,
        contentTextStyle: const TextStyle(
          fontFamily: _sans,
          fontSize: 13,
          color: Colors.white,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color, width: width),
      );

  static TextTheme get _textTheme {
    TextStyle serif({
      double? fontSize,
      FontWeight? fontWeight,
      Color? color,
      double? height,
    }) =>
        TextStyle(
          fontFamily: _serif,
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          height: height,
        );

    TextStyle sans({
      double? fontSize,
      FontWeight? fontWeight,
      Color? color,
      double? height,
    }) =>
        TextStyle(
          fontFamily: _sans,
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          height: height,
        );

    return TextTheme(
      displayLarge: serif(fontSize: 48, height: 1.08, color: AppColors.inkPrimary),
      displayMedium: serif(fontSize: 40, height: 1.1, color: AppColors.inkPrimary),
      headlineLarge: serif(fontSize: 32, height: 1.15, color: AppColors.inkPrimary),
      headlineMedium: serif(fontSize: 26, color: AppColors.inkPrimary),
      headlineSmall: serif(fontSize: 22, color: AppColors.inkPrimary),
      titleLarge: sans(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.inkPrimary),
      titleMedium: sans(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.inkPrimary),
      titleSmall: sans(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.inkPrimary),
      bodyLarge: sans(fontSize: 16, color: AppColors.inkPrimary),
      bodyMedium: sans(fontSize: 14, color: AppColors.inkSecondary),
      bodySmall: sans(fontSize: 12, color: AppColors.inkMuted),
      labelLarge: sans(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.inkPrimary),
      labelMedium: sans(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.inkSecondary),
      labelSmall: sans(fontSize: 11, color: AppColors.inkMuted),
    );
  }
}
