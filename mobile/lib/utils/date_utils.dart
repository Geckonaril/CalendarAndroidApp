import 'package:flutter/material.dart';

/// Türkçe tarih/saat biçimlendirme yardımcıları.
class TarihYardimci {
  static const aylar = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  static const gunler = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  static bool ayniGun(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static DateTime gunBasi(DateTime d) => DateTime(d.year, d.month, d.day);

  static String ikiHane(int n) => n.toString().padLeft(2, '0');

  /// 5 Kasım 2026
  static String tarih(DateTime d) => '${d.day} ${aylar[d.month - 1]} ${d.year}';

  /// 5 Kas 2026, Per
  static String kisaTarih(DateTime d) =>
      '${d.day} ${aylar[d.month - 1].substring(0, 3)} ${d.year}, '
      '${gunler[d.weekday - 1].substring(0, 3)}';

  /// 14:30
  static String saat(DateTime d) => '${ikiHane(d.hour)}:${ikiHane(d.minute)}';

  static String saatOfDay(TimeOfDay t) =>
      '${ikiHane(t.hour)}:${ikiHane(t.minute)}';
}

/// "#RRGGBB" biçimindeki rengi Color nesnesine çevirir.
Color renkCoz(String? hex, {Color varsayilan = const Color(0xFF6655D9)}) {
  if (hex == null) return varsayilan;

  final temiz = hex.replaceFirst('#', '');
  if (temiz.length != 6) return varsayilan;

  final deger = int.tryParse(temiz, radix: 16);
  if (deger == null) return varsayilan;

  return Color(0xFF000000 | deger);
}
