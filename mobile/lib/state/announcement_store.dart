import 'package:flutter/foundation.dart';

import '../models/announcement.dart';
import '../services/announcement_service.dart';
import '../services/api_client.dart';
import 'settings_controller.dart';

/// Ana ekranda gösterilecek duyuru. Kapatılan duyurular
/// bu telefonda bir daha gösterilmez.
class AnnouncementStore extends ChangeNotifier {
  final AnnouncementService _service;
  final SettingsController _settings;

  AnnouncementStore({required this._service, required this._settings});

  List<Announcement> _items = const [];

  /// Kapatılmamış en yeni duyuru.
  Announcement? get current {
    final dismissed = _settings.dismissedAnnouncements;
    return _items.where((item) => !dismissed.contains(item.id)).firstOrNull;
  }

  /// Duyurular ikincil bilgidir; yüklenemezse uyarı gösterilmez.
  Future<void> load() async {
    try {
      _items = await _service.active();
      notifyListeners();
    } on ApiException catch (error) {
      debugPrint('Duyurular yüklenemedi: $error');
    }
  }

  void dismiss(Announcement announcement) {
    // Yayından kalkmış duyuruların kaydı birikmesin.
    final active = {for (final item in _items) item.id};

    _settings.dismissedAnnouncements = {
      ..._settings.dismissedAnnouncements.intersection(active),
      announcement.id,
    };
    notifyListeners();
  }

  void clear() {
    _items = const [];
    notifyListeners();
  }
}
