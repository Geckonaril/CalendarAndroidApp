import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'view_controller.dart';

/// Cihazda saklanan görünüm tercihleri.
class SettingsController extends ChangeNotifier {
  static const durations = [15, 30, 45, 60, 90, 120];

  static const _themeKey = 'theme_mode';
  static const _firstWeekdayKey = 'first_weekday';
  static const _defaultViewKey = 'default_view';
  static const _lastViewKey = 'last_view';
  static const _durationKey = 'default_duration';
  static const _weekNumbersKey = 'show_week_numbers';
  static const _holidaysKey = 'show_holidays';
  static const _notificationsKey = 'notifications_enabled';
  static const _askedNotificationsKey = 'notifications_asked';
  static const _reminderKey = 'default_reminder';
  static const _announcementsKey = 'dismissed_announcements';
  static const _allDayReminderKey = 'default_all_day_reminder';

  /// "Hatırlatıcı yok" seçimi, hiç seçim yapılmamış olmasından ayrılır.
  static const _noReminder = -1 << 30;

  final SharedPreferences _prefs;

  SettingsController(this._prefs);

  static Future<SettingsController> load() async =>
      SettingsController(await SharedPreferences.getInstance());

  ThemeMode get themeMode => ThemeMode.values.firstWhere(
    (mode) => mode.name == _prefs.getString(_themeKey),
    orElse: () => ThemeMode.system,
  );

  set themeMode(ThemeMode value) => _set(_themeKey, value.name);

  /// Haftanın ilk günü (1 = Pazartesi … 7 = Pazar).
  int get firstWeekday => _prefs.getInt(_firstWeekdayKey) ?? DateTime.monday;

  set firstWeekday(int value) => _set(_firstWeekdayKey, value);

  /// Açılışta gösterilecek görünüm; null ise son kullanılan.
  CalendarViewType? get defaultView => _view(_defaultViewKey);

  set defaultView(CalendarViewType? value) =>
      _set(_defaultViewKey, value?.name ?? '');

  /// Uygulama açılırken gösterilecek görünüm.
  CalendarViewType get initialView =>
      defaultView ?? _view(_lastViewKey) ?? CalendarViewType.month;

  /// Yalnızca bir sonraki açılış için saklanır, arayüzü yenilemez.
  void rememberView(CalendarViewType value) =>
      _prefs.setString(_lastViewKey, value.name);

  /// Yeni etkinliğin varsayılan süresi (dakika).
  int get defaultDuration => _prefs.getInt(_durationKey) ?? 60;

  set defaultDuration(int value) => _set(_durationKey, value);

  bool get showWeekNumbers => _prefs.getBool(_weekNumbersKey) ?? false;

  set showWeekNumbers(bool value) => _set(_weekNumbersKey, value);

  bool get showHolidays => _prefs.getBool(_holidaysKey) ?? true;

  set showHolidays(bool value) => _set(_holidaysKey, value);

  /// Bu telefonda etkinlik bildirimleri gösterilsin mi?
  bool get notificationsEnabled => _prefs.getBool(_notificationsKey) ?? true;

  set notificationsEnabled(bool value) => _set(_notificationsKey, value);

  /// Android bildirim izni daha önce istendi mi?
  bool get hasAskedNotifications =>
      _prefs.getBool(_askedNotificationsKey) ?? false;

  set hasAskedNotifications(bool value) => _set(_askedNotificationsKey, value);

  /// Yeni etkinliğe eklenen hatırlatıcı (başlangıçtan kaç dakika önce);
  /// null ise eklenmez.
  int? defaultReminder({required bool isAllDay}) {
    final minutes = isAllDay
        ? _prefs.getInt(_allDayReminderKey) ?? -540
        : _prefs.getInt(_reminderKey) ?? 30;
    return minutes == _noReminder ? null : minutes;
  }

  void setDefaultReminder(int? minutes, {required bool isAllDay}) => _set(
    isAllDay ? _allDayReminderKey : _reminderKey,
    minutes ?? _noReminder,
  );

  /// Kullanıcının kapattığı duyuruların kimlikleri.
  Set<int> get dismissedAnnouncements => {
    for (final id in _prefs.getStringList(_announcementsKey) ?? const [])
      ?int.tryParse(id),
  };

  set dismissedAnnouncements(Set<int> value) =>
      _prefs.setStringList(_announcementsKey, [for (final id in value) '$id']);

  CalendarViewType? _view(String key) {
    final name = _prefs.getString(key);
    for (final view in CalendarViewType.values) {
      if (view.name == name) return view;
    }
    return null;
  }

  void _set(String key, Object value) {
    switch (value) {
      case String text:
        _prefs.setString(key, text);
      case int number:
        _prefs.setInt(key, number);
      case bool flag:
        _prefs.setBool(key, flag);
    }
    notifyListeners();
  }
}
