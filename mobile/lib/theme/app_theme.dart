import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

/// Uygulamanın açık ve koyu teması.
abstract final class AppTheme {
  /// Takvim+ moru.
  static const brand = Color(0xFF6655D9);

  /// Kart ve alanların köşe yarıçapları.
  static const cardRadius = 20.0;
  static const fieldRadius = 14.0;

  static final light = _build(Brightness.light, AppColors.light);
  static final dark = _build(Brightness.dark, AppColors.dark);

  /// Durum çubuğu ve gezinme çubuğu simgelerinin rengi.
  static SystemUiOverlayStyle overlayStyle(Brightness brightness) {
    final icons = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;

    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: brightness,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static ColorScheme _scheme(Brightness brightness, AppColors colors) {
    final isDark = brightness == Brightness.dark;
    final onSurface = isDark
        ? const Color(0xFFEDECF5)
        : const Color(0xFF1C1B2A);

    return ColorScheme.fromSeed(
      seedColor: brand,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFFB9AEFF) : brand,
      onPrimary: isDark ? const Color(0xFF20155F) : Colors.white,
      primaryContainer: colors.selection,
      onPrimaryContainer: isDark
          ? const Color(0xFFDDD7FF)
          : const Color(0xFF31248F),
      secondaryContainer: colors.selection,
      onSecondaryContainer: isDark
          ? const Color(0xFFDDD7FF)
          : const Color(0xFF31248F),
      error: isDark ? const Color(0xFFFF8A80) : const Color(0xFFC2342C),
      onError: isDark ? const Color(0xFF4A0D09) : Colors.white,
      surface: colors.background,
      onSurface: onSurface,
      onSurfaceVariant: colors.muted,
      surfaceContainerLowest: colors.sheet,
      surfaceContainerLow: colors.sheet,
      surfaceContainer: colors.sheet,
      surfaceContainerHigh: colors.sheet,
      surfaceContainerHighest: colors.raised,
      outline: colors.faint,
      outlineVariant: colors.line,
      surfaceTint: Colors.transparent,
      inverseSurface: isDark
          ? const Color(0xFFEDECF5)
          : const Color(0xFF2A2937),
      onInverseSurface: isDark ? const Color(0xFF1C1B2A) : Colors.white,
      inversePrimary: isDark ? brand : const Color(0xFFC4BBFF),
    );
  }

  static TextTheme _textTheme(TextTheme base, Color color) => base
      .copyWith(
        headlineMedium: base.headlineMedium?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        headlineSmall: base.headlineSmall?.copyWith(
          fontSize: 23,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: base.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: base.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        titleSmall: base.titleSmall?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, letterSpacing: 0),
        bodyMedium: base.bodyMedium?.copyWith(fontSize: 14, letterSpacing: 0),
        bodySmall: base.bodySmall?.copyWith(fontSize: 12.5, letterSpacing: 0),
        labelLarge: base.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        labelMedium: base.labelMedium?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        labelSmall: base.labelSmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
      )
      .apply(bodyColor: color, displayColor: color);

  static ThemeData _build(Brightness brightness, AppColors colors) {
    final scheme = _scheme(brightness, colors);
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    final text = _textTheme(base.textTheme, scheme.onSurface);

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(fieldRadius),
      borderSide: BorderSide.none,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(fieldRadius),
    );

    return base.copyWith(
      extensions: [colors],
      textTheme: text,
      scaffoldBackgroundColor: colors.background,
      dividerTheme: DividerThemeData(
        color: colors.line,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: overlayStyle(brightness),
      ),
      cardTheme: CardThemeData(
        color: colors.sheet,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.muted,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodySmall?.copyWith(color: colors.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: text.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          side: BorderSide(color: colors.line),
          shape: buttonShape,
          textStyle: text.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: buttonShape,
          textStyle: text.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.raised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        disabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
        hintStyle: TextStyle(color: colors.muted),
        prefixIconColor: colors.muted,
        suffixIconColor: colors.muted,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.sheet,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: colors.faint,
        dragHandleSize: const Size(36, 4),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.sheet,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: colors.muted,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: colors.sheet,
        surfaceTintColor: Colors.transparent,
        headerHeadlineStyle: text.headlineSmall,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: colors.sheet,
        dialBackgroundColor: colors.raised,
        hourMinuteShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(fieldRadius),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.sheet,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: colors.shadow,
        textStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.inversePrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(fieldRadius),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: Colors.transparent,
      ),
    );
  }
}
