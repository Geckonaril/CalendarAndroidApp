import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/calendar_event.dart';
import '../models/event_query.dart';
import '../services/api_client.dart';
import 'calendar_store.dart';

/// Etkinlik listesinin ölçütlerini ve sayfa sayfa gelen sonuçlarını tutar.
class EventSearchController extends ChangeNotifier {
  static const _pageSize = 30;
  static const _typingDelay = Duration(milliseconds: 300);

  final CalendarStore _store;

  EventQuery _query = const EventQuery();
  final List<CalendarEvent> _items = [];
  EventPage? _lastPage;
  int _page = 0;

  bool _isLoading = false;
  String? _error;

  Timer? _typing;
  bool _isDisposed = false;

  /// Her yeni aramada artar; geç gelen eski yanıtlar yok sayılır.
  int _searchId = 0;
  int _seenVersion;

  EventSearchController(this._store) : _seenVersion = _store.eventsVersion {
    _store.addListener(_onStoreChanged);
    search();
  }

  EventQuery get query => _query;

  bool get isLoading => _isLoading;

  String? get error => _error;

  /// En az bir yanıt geldi mi? (Boş sonuç ile ilk yüklemeyi ayırır.)
  bool get isReady => _lastPage != null;

  /// "Geri al" süresi dolmamış silmeler listede gösterilmez.
  List<CalendarEvent> get items =>
      _items.where((event) => !_store.isBeingDeleted(event)).toList();

  int? countOf(EventPeriod period) => _lastPage?.countOf(period);

  bool get hasMore =>
      _page * _pageSize < (_lastPage?.countOf(_query.period) ?? 0);

  /// Yazarken her harfte istek gönderilmez.
  void setText(String text) {
    if (text == _query.text) return;
    _query = _query.copyWith(text: text);
    notifyListeners();

    _typing?.cancel();
    _typing = Timer(_typingDelay, search);
  }

  void setQuery(EventQuery query) {
    _query = query;
    search();
  }

  /// Ölçütlere göre baştan arar. Eski sonuçlar yanıt gelene kadar kalır.
  Future<void> search() {
    _typing?.cancel();
    return _load(1, 1);
  }

  Future<void> loadMore() async {
    if (_isLoading || !hasMore) return;
    await _load(_page + 1, _page + 1);
  }

  /// [first]–[last] sayfalarını yükler; ilk sayfa listeyi baştan kurar.
  Future<void> _load(int first, int last) async {
    final id = ++_searchId;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final pages = await Future.wait([
        for (var page = first; page <= last; page++)
          _store.searchEvents(_query, page: page, pageSize: _pageSize),
      ]);
      if (id != _searchId || _isDisposed) return;

      if (first == 1) _items.clear();

      // Sayfalar arasında bir etkinlik bittiyse sıra kayabilir;
      // aynı etkinlik iki kez gösterilmez.
      final seen = {for (final event in _items) event.key};
      for (final page in pages) {
        _items.addAll(page.items.where((event) => seen.add(event.key)));
      }

      _lastPage = pages.last;
      _page = last;
    } on ApiException catch (error) {
      if (id != _searchId || _isDisposed) return;
      _error = error.message;
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Etkinlik eklendiğinde, değiştiğinde veya silindiğinde yenilenir.
  /// Yüklenmiş tüm sayfalar okunur; listedeki konum kaybolmaz.
  void _onStoreChanged() {
    if (_store.eventsVersion != _seenVersion) {
      _seenVersion = _store.eventsVersion;
      _typing?.cancel();
      _load(1, _page < 1 ? 1 : _page);
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _typing?.cancel();
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }
}
