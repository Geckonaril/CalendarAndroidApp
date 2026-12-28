import 'package:flutter/foundation.dart';

/// Oturumu açık kullanıcı.
@immutable
class AppUser {
  static const adminRole = 'Admin';
  static const userRole = 'User';

  final int id;
  final String name;
  final String email;
  final String role;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.role = userRole,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['userId'] as int,
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String? ?? userRole,
  );

  /// Yalnızca yönetim menüsünü göstermek içindir;
  /// asıl denetimi her istekte API yapar.
  bool get isAdmin => role == adminRole;

  /// Profil simgesindeki harfler: "Serhat Burak" → "SB".
  String get initials {
    final words = name.trim().split(RegExp(r'\s+'));
    final letters = [
      words.first,
      if (words.length > 1) words.last,
    ].where((word) => word.isNotEmpty).map((word) => word[0]);

    // Türkçede "i" harfinin büyüğü "İ"dir.
    return letters.join().replaceAll('i', 'İ').toUpperCase();
  }
}
