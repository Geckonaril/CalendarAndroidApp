import 'package:flutter/foundation.dart';

/// Etkinlik kategorisi: ad, renk ve simge.
@immutable
class EventCategory {
  final int id;
  final String name;
  final String colorHex;
  final String iconKey;

  /// Herkese açık hazır kategoriler değiştirilemez.
  final bool isSystem;

  final int eventCount;

  const EventCategory({
    required this.id,
    required this.name,
    required this.colorHex,
    required this.iconKey,
    this.isSystem = false,
    this.eventCount = 0,
  });

  factory EventCategory.fromJson(Map<String, dynamic> json) => EventCategory(
    id: json['id'] as int,
    name: json['name'] as String,
    colorHex: json['colorHex'] as String,
    iconKey: json['iconKey'] as String,
    isSystem: json['isSystem'] as bool? ?? false,
    eventCount: json['eventCount'] as int? ?? 0,
  );
}
