import 'package:flutter/foundation.dart';

import 'app_user.dart';

/// Yöneticinin gördüğü kullanıcı bilgisi. Etkinliklerin içeriği
/// kişisel olduğu için API yalnızca sayılarını verir.
@immutable
class AdminUser {
  final AppUser user;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? lastLoginAt;
  final int calendarCount;
  final int eventCount;

  const AdminUser({
    required this.user,
    required this.isActive,
    required this.createdAt,
    this.lastLoginAt,
    required this.calendarCount,
    required this.eventCount,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    final lastLogin = json['lastLoginAtUtc'] as String?;

    return AdminUser(
      user: AppUser.fromJson({...json, 'userId': json['id']}),
      isActive: json['isActive'] as bool,
      createdAt: DateTime.parse(json['createdAtUtc'] as String).toLocal(),
      lastLoginAt: lastLogin == null
          ? null
          : DateTime.parse(lastLogin).toLocal(),
      calendarCount: json['calendarCount'] as int,
      eventCount: json['eventCount'] as int,
    );
  }
}

/// Yönetim ekranındaki özet sayılar.
@immutable
class AdminStats {
  final int userCount;
  final int adminCount;
  final int suspendedCount;
  final int newUserCount;
  final int calendarCount;
  final int eventCount;
  final int systemCategoryCount;
  final int activeAnnouncementCount;

  const AdminStats({
    required this.userCount,
    required this.adminCount,
    required this.suspendedCount,
    required this.newUserCount,
    required this.calendarCount,
    required this.eventCount,
    required this.systemCategoryCount,
    required this.activeAnnouncementCount,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) => AdminStats(
    userCount: json['userCount'] as int,
    adminCount: json['adminCount'] as int,
    suspendedCount: json['suspendedCount'] as int,
    newUserCount: json['newUserCount'] as int,
    calendarCount: json['calendarCount'] as int,
    eventCount: json['eventCount'] as int,
    systemCategoryCount: json['systemCategoryCount'] as int,
    activeAnnouncementCount: json['activeAnnouncementCount'] as int,
  );
}

/// Kullanıcı listesinin hazır filtreleri.
enum UserFilter {
  all('Tümü', {}),
  admins('Yöneticiler', {'role': 'Admin'}),
  suspended('Askıda', {'isActive': 'false'});

  const UserFilter(this.label, this.parameters);

  final String label;
  final Map<String, String> parameters;
}

/// Kullanıcı listesinin bir sayfası.
class UserPage {
  final List<AdminUser> items;
  final int total;

  const UserPage({required this.items, required this.total});
}
