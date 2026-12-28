import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/calendar_event.dart';
import '../state/calendar_store.dart';
import '../state/view_controller.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import '../widgets/event_card.dart';

/// Ajanda: etkinliklerin gün gün alt alta sıralandığı liste.
/// Odaklanan günden başlar; iki yöne de kaydırdıkça yeni aylar yüklenir.
class AgendaView extends StatefulWidget {
  final CalendarViewController view;

  const AgendaView({super.key, required this.view});

  @override
  State<AgendaView> createState() => _AgendaViewState();
}

class _AgendaViewState extends State<AgendaView> {
  /// Listenin ucuna bu kadar yaklaşınca yeni aylar istenir.
  static const _loadThreshold = 900.0;
  static const _monthsPerStep = 3;

  /// Boş bir takvimde ekran dolana kadar en fazla bu kadar ay taranır.
  static const _maxEmptyMonths = 24;

  late final CalendarStore _store;
  final _scroll = ScrollController();
  final _forwardKey = UniqueKey();
  final _listKey = GlobalKey();

  /// Ekrandaki günlerin konumları (üst çubuktaki ayı güncellemek için).
  final Map<DateTime, BuildContext> _visibleDays = {};

  /// Kaydırma konumunun sıfır noktası.
  late DateTime _anchor;

  /// Gösterilen ay aralığı (iki uç dahil).
  late int _firstMonth;
  late int _lastMonth;

  late int _seenJumpCount;

  /// Satırlar yalnızca veri veya aralık değişince yeniden hazırlanır.
  List<Widget>? _pastItems;
  List<Widget>? _futureItems;

  @override
  void initState() {
    super.initState();
    _store = AppScope.of(context).store;
    _seenJumpCount = widget.view.jumpCount;
    _resetRange();

    _store.addListener(_invalidate);
    widget.view.addListener(_onViewChanged);
    _scroll.addListener(_onScroll);
    _afterLayout(_watchRange);
  }

  @override
  void dispose() {
    _store.removeListener(_invalidate);
    widget.view.removeListener(_onViewChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _afterLayout(VoidCallback action) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) action();
      });

  void _invalidate() => setState(() {
    _pastItems = null;
    _futureItems = null;
    _afterLayout(_fillScreen);
  });

  void _resetRange() {
    _anchor = widget.view.focusedDay;
    _firstMonth = Dates.monthIndex(_anchor) - 1;
    _lastMonth = Dates.monthIndex(_anchor) + _monthsPerStep;
  }

  void _watchRange() => _store.watch(
    Dates.monthFromIndex(_firstMonth),
    Dates.monthFromIndex(_lastMonth),
  );

  void _onViewChanged() {
    if (widget.view.jumpCount == _seenJumpCount) return;
    _seenJumpCount = widget.view.jumpCount;

    _resetRange();
    _invalidate();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _watchRange();
  }

  void _onScroll() {
    if (_scroll.position.extentAfter < _loadThreshold) {
      _extendForward();
    } else if (_scroll.position.extentBefore < _loadThreshold) {
      _firstMonth -= _monthsPerStep;
      _invalidate();
      _watchRange();
    }

    _focusTopDay();
  }

  void _extendForward() {
    _lastMonth += _monthsPerStep;
    _invalidate();
    _watchRange();
  }

  /// Az etkinlik varsa liste ekranı doldurmaz ve kaydırılamaz;
  /// bu durumda sonraki aylar kendiliğinden eklenir.
  void _fillScreen() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;

    final months = _lastMonth - Dates.monthIndex(_anchor);
    if (_scroll.position.extentAfter < _loadThreshold &&
        months < _maxEmptyMonths) {
      _extendForward();
    }
  }

  /// Listenin en üstündeki günü odaklar; böylece üst çubuktaki ay
  /// kaydırdıkça değişir, görünüm değişince aynı güne gidilir.
  void _focusTopDay() {
    final list = _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (list == null) return;

    DateTime? topDay;
    var topOffset = double.negativeInfinity;

    for (final MapEntry(key: day, value: context) in _visibleDays.entries) {
      final box = context.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;

      final offset = box.localToGlobal(Offset.zero, ancestor: list).dy;
      if (offset <= 12 && offset > topOffset) {
        topOffset = offset;
        topDay = day;
      }
    }

    if (topDay != null) widget.view.focus(topDay);
  }

  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final past = _pastItems ??= _buildItems(
      Dates.monthFromIndex(_firstMonth),
      _anchor,
    ).reversed.toList();

    final future = _futureItems ??= _buildItems(
      _anchor,
      Dates.monthFromIndex(_lastMonth + 1),
      startsWithMonth: true,
    );

    return CustomScrollView(
      key: _listKey,
      controller: _scroll,
      center: _forwardKey,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverList.builder(
          itemCount: past.length,
          itemBuilder: (context, index) => past[index],
        ),
        SliverList.builder(
          key: _forwardKey,
          itemCount: future.length,
          itemBuilder: (context, index) => future[index],
        ),
        SliverPadding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 24,
          ),
        ),
      ],
    );
  }

  /// [from] (dahil) – [to] (hariç) arasındaki ay başlıkları ve dolu günler.
  List<Widget> _buildItems(
    DateTime from,
    DateTime to, {
    bool startsWithMonth = false,
  }) {
    final items = <Widget>[];

    for (var day = from; day.isBefore(to); day = Dates.addDays(day, 1)) {
      if (day.day == 1 || (startsWithMonth && items.isEmpty)) {
        items.add(_MonthHeader(month: day, isEmpty: _isMonthEmpty(day)));
      }

      final events = _store.eventsOn(day);
      final isPinned = Dates.isToday(day) || day == _anchor;

      if (events.isNotEmpty || isPinned) {
        items.add(
          _AgendaDay(
            key: ValueKey(day),
            day: day,
            events: events,
            isLoaded: _store.isLoaded(day),
            registry: _visibleDays,
            onDayTap: () => widget.view.jumpTo(day, type: CalendarViewType.day),
          ),
        );
      }
    }

    return items;
  }

  bool _isMonthEmpty(DateTime month) {
    if (!_store.isLoaded(month)) return false;

    final lastDay = DateTime(month.year, month.month + 1, 0);
    return _store.eventsBetween(month, lastDay).isEmpty;
  }
}

class _MonthHeader extends StatelessWidget {
  final DateTime month;
  final bool isEmpty;

  const _MonthHeader({required this.month, required this.isEmpty});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(72, 18, 20, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            Dates.monthYear(month),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.titleMedium,
          ),
        ),
        if (isEmpty) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'etkinlik yok',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(
                color: context.colors.muted,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Bir gün: solda tarih, sağda o günün etkinlikleri.
class _AgendaDay extends StatefulWidget {
  final DateTime day;
  final List<CalendarEvent> events;
  final bool isLoaded;
  final Map<DateTime, BuildContext> registry;
  final VoidCallback onDayTap;

  const _AgendaDay({
    super.key,
    required this.day,
    required this.events,
    required this.isLoaded,
    required this.registry,
    required this.onDayTap,
  });

  @override
  State<_AgendaDay> createState() => _AgendaDayState();
}

class _AgendaDayState extends State<_AgendaDay> {
  @override
  void initState() {
    super.initState();
    widget.registry[widget.day] = context;
  }

  @override
  void dispose() {
    widget.registry.remove(widget.day);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final events = widget.events;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            child: _DateBadge(day: widget.day, onTap: widget.onDayTap),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: events.isEmpty
                ? SizedBox(
                    height: 52,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.isLoaded ? 'Planlanmış bir şey yok' : '',
                        style: context.text.bodyMedium?.copyWith(
                          color: context.colors.muted,
                        ),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (final (index, event) in events.indexed)
                        Padding(
                          key: ValueKey(event.key),
                          padding: EdgeInsets.only(top: index == 0 ? 0 : 6),
                          child: SizedBox(
                            width: double.infinity,
                            child: EventCard(event: event, day: widget.day),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  final DateTime day;
  final VoidCallback onTap;

  const _DateBadge({required this.day, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isToday = Dates.isToday(day);
    final isHoliday = AppScope.of(context).store
        .eventsOn(day)
        .any((event) => event.isHoliday);

    return Semantics(
      container: true,
      button: true,
      label: '${Dates.dayMonthWeekday(day)}, gün görünümünü aç',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: Column(
          children: [
            Text(
              Dates.weekdayShort(day.weekday),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isToday ? context.scheme.primary : context.colors.muted,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: isToday
                  ? BoxDecoration(
                      color: context.scheme.primary,
                      shape: BoxShape.circle,
                    )
                  : null,
              child: Text(
                '${day.day}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 19,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: isToday
                      ? context.scheme.onPrimary
                      : isHoliday
                      ? context.colors.holiday
                      : context.scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
