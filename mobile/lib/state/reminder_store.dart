import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/event_reminder.dart';
import '../notifications/reminder_notification.dart';
import '../services/api_client.dart';
import '../services/reminder_service.dart';
import 'settings_controller.dart';

/// Yaklaşan hatırlatmaları API'den okur ve telefonun bildirimlerini
/// bunlarla eşit tutar.
///
/// Etkinlikler her değiştiğinde [sync] çağrılır. Bildirimler telefonda
/// kurulu kaldığı için sonrasında uygulamanın veya API'nin açık olması
/// gerekmez.
class ReminderStore extends ChangeNotifier {
  /// Bildirimlerin ne kadar ilerisi için kurulduğu.
  static const horizon = Duration(days: 60);

  final ReminderService _service;
  final NotificationGateway _notifications;
  final SettingsController _settings;

  ReminderStore({
    required this._service,
    required this._notifications,
    required this._settings,
  });

  /// API oturumun düştüğünü bildirdiğinde çağrılır.
  VoidCallback? onSessionExpired;

  int? _userId;
  List<ReminderOccurrence>? _upcoming;
  String? _error;
  bool _isAllowed = true;

  Future<void>? _running;
  bool _runAgain = false;

  /// Zaman sırasıyla yaklaşan hatırlatmalar; yüklenmediyse null.
  List<ReminderOccurrence>? get upcoming => _upcoming;

  String? get error => _error;

  /// Dokunulan bildirimin etkinliği.
  ValueNotifier<NotificationTarget?> get opened => _notifications.opened;

  /// Android'de bildirim izni verilmiş mi?
  bool get isAllowed => _isAllowed;

  /// Bildirimler ayarlardan veya Android'den kapatılmış mı? Henüz
  /// sorulmamış izin, engel sayılmaz.
  bool get isBlocked =>
      !_settings.notificationsEnabled ||
      (!_isAllowed && _settings.hasAskedNotifications);

  // ---------------------------------------------------------------
  // Oturum

  Future<void> start(int userId) async {
    if (userId != _userId) _upcoming = null;
    _userId = userId;
    await refreshPermission();
    await sync();
  }

  /// Çıkış yapılınca önceki kullanıcının bildirimleri kaldırılır.
  Future<void> stop() async {
    _userId = null;
    _upcoming = null;
    _error = null;
    notifyListeners();
    await _guardPlatform(_notifications.clear);
  }

  // ---------------------------------------------------------------
  // Eşitleme

  /// Art arda gelen çağrılar birleştirilir: çalışan eşitleme bitince
  /// en güncel durumla yalnızca bir kez daha çalışır.
  Future<void> sync() {
    if (_running case final running?) {
      _runAgain = true;
      return running;
    }

    return _running = _syncUntilSettled().whenComplete(() => _running = null);
  }

  Future<void> _syncUntilSettled() async {
    do {
      _runAgain = false;
      await _syncOnce();
    } while (_runAgain);
  }

  Future<void> _syncOnce() async {
    final userId = _userId;
    if (userId == null) return;

    final now = DateTime.now();

    try {
      final upcoming = await _service.upcoming(now, now.add(horizon));
      if (userId != _userId) return;

      _upcoming = upcoming;
      _error = null;
    } on SessionExpiredException {
      onSessionExpired?.call();
      return;
    } on ApiException catch (error) {
      // Kurulu bildirimler olduğu gibi kalır; çevrimdışıyken de çalışır.
      _error = error.message;
      notifyListeners();
      return;
    }

    notifyListeners();
    await _guardPlatform(
      () => _notifications.replaceScheduled(
        _settings.notificationsEnabled
            ? ReminderNotification.plan(_upcoming!, userId: userId, now: now)
            : const [],
        userId: userId,
      ),
    );

    // Bildirimler kurulurken çıkış yapıldıysa geride bir şey kalmasın.
    if (_userId == null) await _guardPlatform(_notifications.clear);
  }

  // ---------------------------------------------------------------
  // İzin

  /// Kullanıcı telefonun ayarlarından dönmüş olabilir.
  Future<void> refreshPermission() => _guardPlatform(() async {
    final isAllowed = await _notifications.isAllowed();
    if (isAllowed == _isAllowed) return;
    _isAllowed = isAllowed;
    notifyListeners();
  });

  /// İlk hatırlatıcı kaydedildiğinde bir kez izin ister.
  Future<void> askPermissionOnce() async {
    if (_isAllowed || _settings.hasAskedNotifications) return;
    await _askPermission();
  }

  /// Kullanıcı bildirimleri açmak istedi. İzin daha önce reddedildiyse
  /// Android pencereyi göstermeyebilir; telefonun ayarları açılır.
  Future<void> unblock() async {
    final wasAsked = _settings.hasAskedNotifications;
    _settings.notificationsEnabled = true;

    if (!_isAllowed && !await _askPermission() && wasAsked) {
      await _guardPlatform(_notifications.openSystemSettings);
    }
    await sync();
  }

  Future<bool> _askPermission() async {
    await _guardPlatform(() async {
      _isAllowed = await _notifications.requestPermission();
    });
    _settings.hasAskedNotifications = true;
    notifyListeners();
    return _isAllowed;
  }

  Future<void> setNotificationsEnabled(bool value) async {
    if (value) return unblock();

    _settings.notificationsEnabled = false;
    notifyListeners();
    await sync();
  }

  Future<void> showSample() => _guardPlatform(_notifications.showSample);

  /// Bildirim sistemindeki bir hata takvimin çalışmasını engellemez.
  Future<void> _guardPlatform(Future<void> Function() action) async {
    try {
      await action();
    } on Exception catch (error) {
      debugPrint('Bildirim işlemi başarısız: $error');
    }
  }
}
