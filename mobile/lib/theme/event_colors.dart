import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import 'app_colors.dart';
import 'app_theme.dart';

/// Kullanıcının seçebileceği adlandırılmış renk.
typedef ColorOption = ({String name, String hex});

/// Takvim, kategori ve etkinlikler için ortak renk paleti.
/// Tonlar birbirine yakın parlaklıkta seçilmiştir; yan yana
/// geldiklerinde hiçbiri diğerlerini bastırmaz.
const List<ColorOption> colorOptions = [
  (name: 'Mor', hex: '#6655D9'),
  (name: 'Leylak', hex: '#9A5BD6'),
  (name: 'Fuşya', hex: '#C24F9E'),
  (name: 'Gül', hex: '#D64A72'),
  (name: 'Kırmızı', hex: '#D1493F'),
  (name: 'Turuncu', hex: '#D9713A'),
  (name: 'Kehribar', hex: '#C08A17'),
  (name: 'Zeytin', hex: '#86871F'),
  (name: 'Yeşil', hex: '#3E9A54'),
  (name: 'Zümrüt', hex: '#1E947A'),
  (name: 'Turkuaz', hex: '#2A8FA8'),
  (name: 'Gökyüzü', hex: '#2F86D1'),
  (name: 'Mavi', hex: '#3B6FD4'),
  (name: 'Lacivert', hex: '#4A5A99'),
  (name: 'Kahve', hex: '#8A6450'),
  (name: 'Gri', hex: '#6B7280'),
];

/// "#RRGGBB" biçimindeki rengi [Color] nesnesine çevirir.
Color colorFromHex(String? hex, {Color fallback = AppTheme.brand}) {
  final digits = hex?.replaceFirst('#', '');
  if (digits == null || digits.length != 6) return fallback;

  final value = int.tryParse(digits, radix: 16);
  return value == null ? fallback : Color(0xFF000000 | value);
}

/// Bir rengin etkinlik kartlarında kullanılan tonları.
@immutable
class EventTone {
  /// Kullanıcının seçtiği renk (koyu temada biraz açılmış).
  final Color accent;

  /// Kartın hafif renkli zemini.
  final Color container;

  /// [container] üzerindeki okunur metin rengi.
  final Color onContainer;

  /// [accent] üzerindeki okunur metin rengi.
  final Color onAccent;

  const EventTone._({
    required this.accent,
    required this.container,
    required this.onContainer,
    required this.onAccent,
  });

  static final Map<(int, Brightness), EventTone> _cache = {};

  factory EventTone.of(Color color, Brightness brightness) =>
      _cache.putIfAbsent((
        color.toARGB32(),
        brightness,
      ), () => EventTone._create(color, brightness));

  factory EventTone._create(Color color, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final surface = isDark ? AppColors.dark.sheet : AppColors.light.sheet;
    final accent = isDark ? Color.lerp(color, Colors.white, 0.18)! : color;

    final container = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.26 : 0.15),
      surface,
    );

    return EventTone._(
      accent: accent,
      container: container,
      onContainer: _readable(
        accent,
        on: container,
        towards: isDark ? Colors.white : const Color(0xFF14131F),
        minimum: 6,
      ),
      onAccent: _contrast(Colors.white, accent) >= 3
          ? Colors.white
          : const Color(0xFF14131F),
    );
  }

  /// [color] tonunu, zeminde yeterince okunana kadar koyultur veya açar.
  static Color _readable(
    Color color, {
    required Color on,
    required Color towards,
    required double minimum,
  }) {
    for (var step = 0.0; step < 1; step += 0.08) {
      final candidate = Color.lerp(color, towards, step)!;
      if (_contrast(candidate, on) >= minimum) return candidate;
    }
    return towards;
  }

  /// WCAG karşıtlık oranı.
  static double _contrast(Color a, Color b) {
    final first = a.computeLuminance() + 0.05;
    final second = b.computeLuminance() + 0.05;
    return first > second ? first / second : second / first;
  }
}

extension EventToneContext on BuildContext {
  EventTone toneOf(String? hex) =>
      EventTone.of(colorFromHex(hex), Theme.of(this).brightness);

  EventTone eventTone(CalendarEvent event) => toneOf(event.effectiveColorHex);
}
