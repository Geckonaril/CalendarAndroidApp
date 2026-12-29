import '../models/calendar_event.dart';
import '../models/event_query.dart';
import 'calendar_store.dart';
import 'paged_search.dart';

/// Etkinlik listesinin ölçütleri ve sonuçları.
class EventSearchController extends PagedSearch<CalendarEvent, EventPage> {
  final CalendarStore _store;

  EventQuery _query = const EventQuery();
  int _seenVersion;

  EventSearchController(this._store) : _seenVersion = _store.eventsVersion {
    _store.addListener(_onStoreChanged);
    search();
  }

  EventQuery get query => _query;

  /// "Geri al" süresi dolmamış silmeler listede gösterilmez.
  @override
  List<CalendarEvent> get items =>
      super.items.where((event) => !_store.isBeingDeleted(event)).toList();

  int? countOf(EventPeriod period) => lastPage?.countOf(period);

  void setText(String text) {
    if (text == _query.text) return;
    _query = _query.copyWith(text: text);
    searchAfterTyping();
  }

  void setQuery(EventQuery query) {
    _query = query;
    search();
  }

  @override
  Future<EventPage> fetch(int page) =>
      _store.searchEvents(_query, page: page, pageSize: PagedSearch.pageSize);

  @override
  List<CalendarEvent> itemsOf(EventPage page) => page.items;

  @override
  int totalOf(EventPage page) => page.countOf(_query.period);

  @override
  Object keyOf(CalendarEvent item) => item.key;

  /// Etkinlik eklendiğinde, değiştiğinde veya silindiğinde yenilenir.
  void _onStoreChanged() {
    if (_store.eventsVersion != _seenVersion) {
      _seenVersion = _store.eventsVersion;
      reload();
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }
}
