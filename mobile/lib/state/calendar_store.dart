import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/turkish_holidays.dart';
import '../models/calendar_event.dart';
import '../models/event_category.dart';
import '../models/event_query.dart';
import '../models/event_reminder.dart';
import '../models/user_calendar.dart';
import '../services/api_client.dart';
import '../services/calendar_service.dart';
import '../services/category_service.dart';
import '../services/event_service.dart';
import '../services/reminder_service.dart';
import '../utils/dates.dart';

/// Ekrandan kaldırılmış ama API'ye henüz bildirilmemiş silme işlemi.
/// "Geri al" süresi dolunca kesinleşir.
class PendingDelete {
  final CalendarEvent event;
  final EventScope scope;

  bool _isCommitting = false;

  PendingDelete(this.event, this.scope);

  bool covers(CalendarEvent other) {
    if (other.isHoliday || other.id != event.id) return false;

    return switch (scope) {
      EventScope.single => other.key == event.key,
      EventScope.following => !other.start.isBefore(event.start),
      EventScope.all => true,
    };
  }
}

/// Takvimler, kategoriler ve etkinlikler için tek veri kaynağı.
///
/// Etkinlikler ay ay önbelleğe alınır: bir görünüm hangi günleri
/// gösterdiğini [watch] ile bildirir, eksik aylar arka planda yüklenir.
class CalendarStore extends ChangeNotifier {
  final EventService _eventService;
  final CalendarService _calendarService;
  final CategoryService _categoryService;
  final ReminderService _reminderService;

  CalendarStore({
    required EventService events,
    required CalendarService calendars,
    required CategoryService categories,
    required ReminderService reminders,
  }) : _eventService = events,
       _calendarService = calendars,
       _categoryService = categories,
       _reminderService = reminders;

  /// Tek istekte istenen en fazla ay sayısı (API sınırı 366 gün).
  static const _maxMonthsPerRequest = 12;

  List<UserCalendar> _calendars = const [];
  List<EventCategory> _categories = const [];

  final Map<int, List<CalendarEvent>> _months = {};
  final Set<int> _loadingMonths = {};
  final Map<int, List<CalendarEvent>> _dayCache = {};

  /// Ay → gün numarası → o güne değen etkinlikler. Her gün için ayın
  /// tamamını taramamak için ay başına bir kez hazırlanır.
  final Map<int, Map<int, List<CalendarEvent>>> _dayIndex = {};
  final List<PendingDelete> _pendingDeletes = [];

  /// Görünümün izlediği aylar (iki uç dahil).
  (int, int)? _watched;

  /// Her yenilemede artar; eski isteklerin yanıtları yok sayılır.
  int _epoch = 0;

  int _eventsVersion = 0;

  /// Bağlantı koptuğunda kendiliğinden yapılan denemelerin aralıkları;
  /// sonuncusu bağlantı gelene kadar yinelenir.
  static const _retryDelays = [
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 40),
  ];

  Timer? _retryTimer;
  int _retryCount = 0;

  bool _showHolidays = true;
  bool _catalogLoaded = false;
  String? _error;

  // ---------------------------------------------------------------
  // Okuma

  List<UserCalendar> get calendars => _calendars;

  List<EventCategory> get categories => _categories;

  /// API'deki etkinlikler her değiştiğinde veya yeniden okunduğunda artar.
  /// Kendi listesini tutan ekranlar ve bildirimler buna göre yenilenir.
  int get eventsVersion => _eventsVersion;

  /// Takvim ve kategori listeleri en az bir kez yüklendi mi?
  bool get isCatalogLoaded => _catalogLoaded;

  UserCalendar? get defaultCalendar =>
      _calendars.where((calendar) => calendar.isDefault).firstOrNull ??
      _calendars.firstOrNull;

  /// Gösterilen aylardan henüz yüklenmemiş olan var mı?
  bool get isLoading => _loadingMonths.any((m) => !_months.containsKey(m));

  String? get error => _error;

  bool get showHolidays => _showHolidays;

  set showHolidays(bool value) {
    if (value == _showHolidays) return;
    _showHolidays = value;
    _changed();
  }

  /// Bu günün etkinlikleri yüklendi mi? (Boş gün ile yüklenmemiş
  /// günü ayırt etmek için.)
  bool isLoaded(DateTime day) => _months.containsKey(Dates.monthIndex(day));

  /// Bir günde gösterilecek etkinlikler; sıralıdır.
  List<CalendarEvent> eventsOn(DateTime day) =>
      _dayCache.putIfAbsent(Dates.dayNumber(day), () {
        final events =
            _indexOf(Dates.monthIndex(day))[Dates.dayNumber(day)] ?? const [];

        return [
          if (_showHolidays) ...TurkishHolidays.between(day, day),
          ...events.where(_isShown),
        ]..sort(CalendarEvent.compare);
      });

  Map<int, List<CalendarEvent>> _indexOf(int month) => _dayIndex.putIfAbsent(
    month,
    () {
      final index = <int, List<CalendarEvent>>{};
      final firstOfMonth = Dates.dayNumber(Dates.monthFromIndex(month));
      final lastOfMonth = Dates.dayNumber(Dates.monthFromIndex(month + 1)) - 1;

      for (final event in _months[month] ?? const <CalendarEvent>[]) {
        final first = math.max(Dates.dayNumber(event.firstDay), firstOfMonth);
        final last = math.min(Dates.dayNumber(event.lastDay), lastOfMonth);

        for (var day = first; day <= last; day++) {
          index.putIfAbsent(day, () => []).add(event);
        }
      }
      return index;
    },
  );

  /// Bir gündeki etkinlik sayısı; resmî tatiller sayılmaz.
  int eventCountOn(DateTime day) =>
      eventsOn(day).where((event) => !event.isHoliday).length;

  /// [firstDay]–[lastDay] (dahil) aralığına değen etkinlikler.
  List<CalendarEvent> eventsBetween(DateTime firstDay, DateTime lastDay) {
    final seen = <String>{};

    return [
      if (_showHolidays) ...TurkishHolidays.between(firstDay, lastDay),
      for (
        var month = Dates.monthIndex(firstDay);
        month <= Dates.monthIndex(lastDay);
        month++
      )
        for (final event in _months[month] ?? const <CalendarEvent>[])
          if (!event.firstDay.isAfter(lastDay) &&
              !event.lastDay.isBefore(firstDay) &&
              _isShown(event) &&
              seen.add(event.key))
            event,
    ];
  }

  /// Ekrandan kaldırılmış, silinmesi henüz kesinleşmemiş etkinlik mi?
  bool isBeingDeleted(CalendarEvent event) =>
      _pendingDeletes.any((pending) => pending.covers(event));

  bool _isShown(CalendarEvent event) {
    if (isBeingDeleted(event)) return false;

    for (final calendar in _calendars) {
      if (calendar.id == event.calendarId) return calendar.isVisible;
    }
    return true;
  }

  // ---------------------------------------------------------------
  // Yükleme

  /// Görünümün gösterdiği aralığı bildirir. Kaydırınca boş ekran
  /// görünmesin diye bir önceki ve sonraki ay da yüklenir.
  void watch(DateTime from, DateTime to) {
    _watched = (Dates.monthIndex(from) - 1, Dates.monthIndex(to) + 1);
    _loadMissing();
  }

  /// Oturum açıldığında veya "Tekrar dene" denildiğinde.
  Future<void> load() async {
    _retryTimer?.cancel();
    _error = null;
    notifyListeners();
    await Future.wait([_loadCatalog(), _loadMissing()]);
  }

  /// Takvim ve kategori listelerini (etkinlik sayılarıyla) yeniler.
  Future<void> refreshCatalog() => _loadCatalog();

  /// Gösterilen ayları API'den yeniden okur. Eski veriler yanıt
  /// gelene kadar ekranda kalır; diğer aylar önbellekten çıkar.
  Future<void> refresh() async {
    final watched = _watched;
    if (watched == null) return;

    _epoch++;
    _loadingMonths.clear();

    await _fetch(_expand(watched), replaceAll: true);

    // Bu sırada başka bir aya geçildiyse eksikler tamamlanır.
    await _loadMissing();

    _eventsVersion++;
    _changed();
  }

  Future<void> _loadCatalog() => _guardLoading(() async {
    final (calendars, categories) = await (
      _calendarService.list(),
      _categoryService.list(),
    ).wait;

    _calendars = calendars;
    _categories = categories;
    _catalogLoaded = true;
    _changed();
  });

  Future<void> _loadMissing() async {
    final watched = _watched;
    if (watched == null) return;

    final missing = _expand(watched)
        .where((m) => !_months.containsKey(m) && !_loadingMonths.contains(m))
        .toList();

    if (missing.isNotEmpty) await _fetch(missing);
  }

  Future<void> _fetch(List<int> months, {bool replaceAll = false}) async {
    final epoch = _epoch;

    _loadingMonths.addAll(months);
    scheduleMicrotask(notifyListeners);

    await _guardLoading(() async {
      final loaded = <int, List<CalendarEvent>>{};

      // Ardışık aylar tek istekte birleştirilir.
      final groups = _contiguousGroups(months);
      final responses = await Future.wait(
        groups.map(
          (group) => _eventService.list(
            Dates.monthFromIndex(group.first),
            Dates.monthFromIndex(group.last + 1),
          ),
        ),
      );

      for (var i = 0; i < groups.length; i++) {
        for (final month in groups[i]) {
          loaded[month] = responses[i]
              .where((event) => _touchesMonth(event, month))
              .toList();
        }
      }

      if (epoch != _epoch) return;

      if (replaceAll) _months.clear();
      _months.addAll(loaded);
      _error = null;
      _stopRetrying();
    });

    if (epoch == _epoch) {
      _loadingMonths.removeAll(months);
      _changed();
    }
  }

  /// Yükleme hatalarını ekrandaki uyarı şeridi için saklar.
  Future<void> _guardLoading(Future<void> Function() action) async {
    try {
      await action();
    } on ParallelWaitError catch (error) {
      final (first, second) = error.errors as (AsyncError?, AsyncError?);
      _reportLoadingError((first ?? second)!.error);
    } on Exception catch (error) {
      _reportLoadingError(error);
    }
  }

  void _reportLoadingError(Object error) {
    // Kullanıcı giriş ekranına yönlendirilir, uyarı gerekmez.
    if (error is SessionExpiredException) return;

    _error = errorText(error);
    notifyListeners();

    if (error is ConnectionException) _scheduleRetry();
  }

  /// Bağlantı geri gelince kullanıcı bir şey yapmadan yenilenir.
  void _scheduleRetry() {
    if (_retryTimer?.isActive ?? false) return;

    final delay = _retryDelays[_retryCount.clamp(0, _retryDelays.length - 1)];
    _retryCount++;

    _retryTimer = Timer(delay, () async {
      await Future.wait([_loadCatalog(), refresh()]);
    });
  }

  void _stopRetrying() {
    _retryTimer?.cancel();
    _retryCount = 0;
  }

  static List<int> _expand((int, int) range) => [
    for (var month = range.$1; month <= range.$2; month++) month,
  ];

  static List<List<int>> _contiguousGroups(List<int> months) {
    final groups = <List<int>>[];

    for (final month in months) {
      final last = groups.lastOrNull;

      if (last != null &&
          month == last.last + 1 &&
          last.length < _maxMonthsPerRequest) {
        last.add(month);
      } else {
        groups.add([month]);
      }
    }
    return groups;
  }

  static bool _touchesMonth(CalendarEvent event, int month) =>
      Dates.monthIndex(event.firstDay) <= month &&
      Dates.monthIndex(event.lastDay) >= month;

  // ---------------------------------------------------------------
  // Etkinlik işlemleri

  /// Ay önbelleğinden bağımsız arama: kullanıcının tüm etkinliklerine
  /// bakar, gizli takvimler de dahildir.
  Future<EventPage> searchEvents(
    EventQuery query, {
    int page = 1,
    int pageSize = 30,
  }) => _eventService.search(query, page: page, pageSize: pageSize);

  Future<CalendarEvent> findEvent(int id, {String? occurrenceDate}) =>
      _eventService.get(id, occurrenceDate: occurrenceDate);

  /// [start]–[end] arasında saati çakışan diğer etkinlikler.
  /// Tüm gün etkinlikleri ve [exceptId] etkinliğin kendisi sayılmaz.
  Future<List<CalendarEvent>> findConflicts(
    DateTime start,
    DateTime end, {
    int? exceptId,
  }) async {
    final events = await _eventService.list(start, end);

    return [
      for (final event in events)
        if (!event.belongsToAllDayRow &&
            event.id != exceptId &&
            event.end.isAfter(start) &&
            !isBeingDeleted(event))
          event,
    ];
  }

  /// Hatırlatıcıyı açar veya kapatır; seride tüm tekrarlar için geçerlidir.
  Future<void> setReminderEnabled(
    EventReminder reminder,
    bool isEnabled,
  ) async {
    await _reminderService.setEnabled(reminder, isEnabled);
    unawaited(refresh());
  }

  /// Etkinliği kaydeder ve API'nin döndürdüğü son hâlini verir.
  /// [reminders] verilmezse hatırlatıcılar değişmez.
  Future<CalendarEvent> saveEvent(
    CalendarEvent event, {
    CalendarEvent? original,
    EventScope scope = EventScope.all,
    List<int>? reminders,
  }) async {
    final CalendarEvent saved;

    try {
      saved = event.id == null
          ? await _eventService.create(event, reminders: reminders)
          : await _eventService.update(event, scope, reminders: reminders);
    } on ConnectionException catch (error) {
      // İşlem sunucuda tamamlanmış olabilir; takvim gerçek durumu göstersin.
      if (error.isTimeout) unawaited(refresh());
      rethrow;
    }

    // Tek seferlik etkinlik beklemeden gösterilir;
    // serilerin tekrarlarını API hesaplar.
    if (!saved.isRecurring && !(original?.isRecurring ?? false)) {
      _replaceLocal(original, saved);
    }

    unawaited(refresh());
    return saved;
  }

  /// Sürükleyip bırakılan etkinliği yeni yerinde hemen gösterir,
  /// ardından API'ye kaydeder. Hata olursa eski yerine döner.
  Future<CalendarEvent> moveEvent(
    CalendarEvent event,
    CalendarEvent moved, {
    EventScope scope = EventScope.all,
  }) async {
    _replaceLocal(event, moved);

    try {
      return await saveEvent(moved, original: event, scope: scope);
    } catch (_) {
      _replaceLocal(moved, event);
      rethrow;
    }
  }

  /// Etkinliği ekrandan kaldırır; silme [commitDelete] ile kesinleşir.
  PendingDelete hideEvent(CalendarEvent event, EventScope scope) {
    final pending = PendingDelete(event, scope);
    _pendingDeletes.add(pending);
    _changed();
    return pending;
  }

  void restoreEvent(PendingDelete pending) {
    _pendingDeletes.remove(pending);
    _changed();
  }

  Future<void> commitDelete(PendingDelete pending) async {
    if (pending._isCommitting || !_pendingDeletes.contains(pending)) return;
    pending._isCommitting = true;

    try {
      await _eventService.delete(pending.event, pending.scope);
      for (final month in _months.values) {
        month.removeWhere(pending.covers);
      }
      await refresh();
    } finally {
      _pendingDeletes.remove(pending);
      _changed();
    }
  }

  /// Bekleyen silmeleri hemen tamamlar: oturum kapatılırken veya
  /// "geri al" bildiriminin yerini yenisi aldığında. Ulaşılamayan
  /// silme işlemi geri alınmış sayılır, etkinlik yeniden görünür.
  Future<void> flushPendingDeletes() async {
    for (final pending in [..._pendingDeletes]) {
      try {
        await commitDelete(pending);
      } on ApiException catch (error) {
        debugPrint('Silme tamamlanamadı: $error');
      }
    }
  }

  void _replaceLocal(CalendarEvent? oldEvent, CalendarEvent newEvent) {
    if (oldEvent != null) {
      for (final month in _months.values) {
        month.removeWhere((event) => event.key == oldEvent.key);
      }
    }

    for (final MapEntry(key: month, value: events) in _months.entries) {
      if (_touchesMonth(newEvent, month)) {
        events
          ..removeWhere((event) => event.key == newEvent.key)
          ..add(newEvent);
      }
    }
    _changed();
  }

  // ---------------------------------------------------------------
  // Takvim işlemleri

  Future<void> saveCalendar({
    int? id,
    required String name,
    String? description,
    required String colorHex,
    bool isDefault = false,
  }) async {
    if (id == null) {
      await _calendarService.create(
        name: name,
        description: description,
        colorHex: colorHex,
        isDefault: isDefault,
      );
    } else {
      await _calendarService.update(
        id,
        name: name,
        description: description,
        colorHex: colorHex,
        isDefault: isDefault,
      );
    }

    _calendars = await _calendarService.list();
    _changed();

    // Etkinlikler takvimin adını ve rengini taşıdığı için yenilenir.
    if (id != null) unawaited(refresh());
  }

  Future<void> deleteCalendar(UserCalendar calendar) async {
    await _calendarService.delete(calendar.id);

    _calendars = _calendars.where((c) => c.id != calendar.id).toList();
    for (final month in _months.values) {
      month.removeWhere((event) => event.calendarId == calendar.id);
    }
    _eventsVersion++;
    _changed();
  }

  Future<void> toggleCalendar(UserCalendar calendar) => _setVisible({
    for (final c in _calendars)
      if (c.id == calendar.id ? !c.isVisible : c.isVisible) c.id,
  });

  Future<void> showOnlyCalendar(UserCalendar calendar) =>
      _setVisible({calendar.id});

  Future<void> showAllCalendars() =>
      _setVisible({for (final calendar in _calendars) calendar.id});

  Set<int>? _visibilityToSave;
  bool _isSavingVisibility = false;

  /// Seçim ekrana anında yansır. Art arda yapılan değişikliklerde
  /// yalnızca son durum gönderilir; hata olursa sunucudaki durum gelir.
  Future<void> _setVisible(Set<int> ids) async {
    _calendars = [
      for (final calendar in _calendars)
        calendar.withVisibility(ids.contains(calendar.id)),
    ];
    _changed();

    _visibilityToSave = ids;
    if (_isSavingVisibility) return;
    _isSavingVisibility = true;

    try {
      while (_visibilityToSave != null) {
        final next = _visibilityToSave!;
        _visibilityToSave = null;
        await _calendarService.setVisible(next);
      }
    } on ApiException {
      _visibilityToSave = null;
      unawaited(_loadCatalog());
      rethrow;
    } finally {
      _isSavingVisibility = false;
    }
  }

  // ---------------------------------------------------------------
  // Kategori işlemleri

  Future<EventCategory> saveCategory({
    int? id,
    required String name,
    required String colorHex,
    required String iconKey,
  }) async {
    final saved = id == null
        ? await _categoryService.create(
            name: name,
            colorHex: colorHex,
            iconKey: iconKey,
          )
        : await _categoryService.update(
            id,
            name: name,
            colorHex: colorHex,
            iconKey: iconKey,
          );

    _categories = await _categoryService.list();
    _changed();

    if (id != null) unawaited(refresh());
    return saved;
  }

  Future<void> deleteCategory(EventCategory category) async {
    await _categoryService.delete(category.id);

    _categories = _categories.where((c) => c.id != category.id).toList();
    _changed();
    unawaited(refresh());
  }

  // ---------------------------------------------------------------

  /// Kullanıcı değiştiğinde tüm verileri temizler.
  void reset() {
    _epoch++;
    _stopRetrying();
    _calendars = const [];
    _categories = const [];
    _catalogLoaded = false;
    _months.clear();
    _loadingMonths.clear();
    _pendingDeletes.clear();
    _error = null;
    _watched = null;
    _changed();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  void _changed() {
    _dayCache.clear();
    _dayIndex.clear();
    notifyListeners();
  }
}
