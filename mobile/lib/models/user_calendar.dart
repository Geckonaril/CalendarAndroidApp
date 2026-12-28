import 'package:flutter/foundation.dart';

/// Kullanıcının takvimlerinden biri (Okul, İş, Kişisel…).
@immutable
class UserCalendar {
  final int id;
  final String name;
  final String? description;
  final String colorHex;

  /// Etkinlikleri görünümlerde gösteriliyor mu?
  final bool isVisible;

  /// Takvim seçilmeden eklenen etkinliklerin gittiği takvim.
  final bool isDefault;

  final int eventCount;

  const UserCalendar({
    required this.id,
    required this.name,
    this.description,
    required this.colorHex,
    this.isVisible = true,
    this.isDefault = false,
    this.eventCount = 0,
  });

  factory UserCalendar.fromJson(Map<String, dynamic> json) => UserCalendar(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String?,
    colorHex: json['colorHex'] as String,
    isVisible: json['isVisible'] as bool? ?? true,
    isDefault: json['isDefault'] as bool? ?? false,
    eventCount: json['eventCount'] as int? ?? 0,
  );

  UserCalendar withVisibility(bool visible) => UserCalendar(
    id: id,
    name: name,
    description: description,
    colorHex: colorHex,
    isVisible: visible,
    isDefault: isDefault,
    eventCount: eventCount,
  );
}
