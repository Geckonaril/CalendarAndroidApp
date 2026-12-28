import 'package:flutter/foundation.dart';

/// Yöneticinin tüm kullanıcılara gösterdiği duyuru.
@immutable
class Announcement {
  final int id;
  final String title;
  final String message;
  final DateTime createdAt;

  /// Bu andan sonra gösterilmez; null ise süresizdir.
  final DateTime? expiresAt;
  final bool isActive;

  const Announcement({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.expiresAt,
    this.isActive = true,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    final expiresAt = json['expiresAtUtc'] as String?;

    return Announcement(
      id: json['id'] as int,
      title: json['title'] as String,
      message: json['message'] as String,
      createdAt: DateTime.parse(json['createdAtUtc'] as String).toLocal(),
      expiresAt: expiresAt == null ? null : DateTime.parse(expiresAt).toLocal(),
      isActive: json['isActive'] as bool,
    );
  }
}
