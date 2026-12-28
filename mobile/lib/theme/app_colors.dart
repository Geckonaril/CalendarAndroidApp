import 'package:flutter/material.dart';

/// Material renk şemasının karşılamadığı, takvime özgü renkler.
/// Açık ve koyu tema aynı adları kullanır: `context.colors.muted`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// Uygulama zemini.
  final Color background;

  /// Zeminin üstünde duran yüzey: kartlar, takvim gövdesi.
  final Color sheet;

  /// [sheet] üstündeki alanlar: giriş kutuları, çipler.
  final Color raised;

  /// Izgara ve ayırıcı çizgiler.
  final Color line;

  /// İkincil metin ve simgeler.
  final Color muted;

  /// Pasif metin: ay dışındaki günler.
  final Color faint;

  /// Resmî tatiller.
  final Color holiday;

  /// "Şu an" çizgisi.
  final Color now;

  /// Seçili günün zemini.
  final Color selection;

  /// Hafta sonu sütunlarının hafif zemini.
  final Color weekend;

  final Color shadow;

  const AppColors({
    required this.background,
    required this.sheet,
    required this.raised,
    required this.line,
    required this.muted,
    required this.faint,
    required this.holiday,
    required this.now,
    required this.selection,
    required this.weekend,
    required this.shadow,
  });

  static const light = AppColors(
    background: Color(0xFFF4F4F9),
    sheet: Color(0xFFFFFFFF),
    raised: Color(0xFFF1F1F7),
    line: Color(0xFFE8E8F0),
    muted: Color(0xFF666577),
    faint: Color(0xFFB3B2C1),
    holiday: Color(0xFFC93B32),
    now: Color(0xFFE0403A),
    selection: Color(0xFFE6E2FC),
    weekend: Color(0xFFFAFAFD),
    shadow: Color(0x1F2A2358),
  );

  static const dark = AppColors(
    background: Color(0xFF0E0E12),
    sheet: Color(0xFF18181F),
    raised: Color(0xFF24242D),
    line: Color(0xFF2B2B35),
    muted: Color(0xFFA7A6B8),
    faint: Color(0xFF5C5B6B),
    holiday: Color(0xFFFF8A80),
    now: Color(0xFFFF6B62),
    selection: Color(0xFF322C5C),
    weekend: Color(0xFF1C1C24),
    shadow: Color(0x66000000),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;

    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;

    return AppColors(
      background: mix(background, other.background),
      sheet: mix(sheet, other.sheet),
      raised: mix(raised, other.raised),
      line: mix(line, other.line),
      muted: mix(muted, other.muted),
      faint: mix(faint, other.faint),
      holiday: mix(holiday, other.holiday),
      now: mix(now, other.now),
      selection: mix(selection, other.selection),
      weekend: mix(weekend, other.weekend),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  ColorScheme get scheme => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}
