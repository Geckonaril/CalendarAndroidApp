import 'package:flutter/foundation.dart';
import 'package:takvim_mobile/notifications/reminder_notification.dart';

/// Testlerde telefonun bildirim sisteminin yerine geçer.
class FakeNotifications implements NotificationGateway {
  /// Kurulu bildirimler, zaman sırasıyla.
  List<ReminderNotification> scheduled = [];

  bool allowed = true;

  /// İzin penceresinde kullanıcının vereceği yanıt.
  bool willAllow = true;

  int permissionRequests = 0;
  int settingsOpened = 0;
  int samplesShown = 0;

  @override
  final ValueNotifier<NotificationTarget?> opened = ValueNotifier(null);

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed = willAllow;
  }

  @override
  Future<void> openSystemSettings() async => settingsOpened++;

  @override
  Future<void> replaceScheduled(
    List<ReminderNotification> notifications, {
    required int userId,
  }) async => scheduled = notifications;

  @override
  Future<void> clear() async => scheduled = [];

  @override
  Future<void> showSample() async => samplesShown++;
}
