import 'package:flutter/widgets.dart';

import 'models/app_user.dart';
import 'services/admin_service.dart';
import 'services/auth_service.dart';
import 'state/announcement_store.dart';
import 'state/calendar_store.dart';
import 'state/reminder_store.dart';
import 'state/settings_controller.dart';

/// Ortak nesneleri tüm ekranlara ulaştırır: `AppScope.of(context).store`.
///
/// Nesneler uygulama boyunca değişmez; ekranlar değişiklikleri
/// ilgili denetleyiciyi dinleyerek izler.
class AppScope extends InheritedWidget {
  final SettingsController settings;
  final CalendarStore store;
  final ReminderStore reminders;
  final AnnouncementStore announcements;
  final AdminService admin;
  final AuthService auth;
  final AppUser? user;

  /// Kullanıcı adını değiştirdiğinde çağrılır.
  final ValueChanged<AppUser> onUserChanged;

  final Future<void> Function({bool isAccountDeleted}) logout;

  const AppScope({
    super.key,
    required this.settings,
    required this.store,
    required this.reminders,
    required this.announcements,
    required this.admin,
    required this.auth,
    required this.user,
    required this.onUserChanged,
    required this.logout,
    required super.child,
  });

  static AppScope of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope bulunamadı.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => user != oldWidget.user;
}
