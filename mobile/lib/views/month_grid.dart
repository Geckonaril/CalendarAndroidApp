import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../state/calendar_store.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';
import '../utils/dates.dart';
import '../utils/event_layout.dart';
import '../widgets/day_cell.dart';

/// Sayfa çizim sırasında değiştirilemediği için işi kare sonuna bırakır.
void _afterBuild(Future<void> Function() action) =>
    WidgetsBinding.instance.addPostFrameCallback((_) => action());

/// Komşu sayfaya kayarak, uzaktaki sayfaya doğrudan geçer.
Future<void> _goToPage(PageController pages, int target) async {
  if (!pages.hasClients) return;

  final distance = (target - pages.page!.round()).abs();
  if (distance == 0) return;

  if (distance == 1) {
    await pages.animateToPage(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  } else {
    pages.jumpToPage(target);
  }
}

/// Aylar arasında yatay kaydırma.
class MonthPager extends StatefulWidget {
  final DateTime focusedDay;

  /// Ay hâlindeki satır yüksekliği.
  final double rowHeight;

  /// Tam ekranda satırların paylaştığı toplam yükseklik.
  final double fullRowsHeight;

  /// 0: noktalı ızgara, 1: etkinlik başlıklı tam ekran.
  final double expansion;

  /// Geniş ekranda günün listesi ızgaranın yanındadır; ızgara tüm
  /// yüksekliği doldurur.
  final bool isSideBySide;

  final ValueChanged<DateTime> onDayTap;
  final ValueChanged<DateTime> onFocus;

  const MonthPager({
    super.key,
    required this.focusedDay,
    required this.rowHeight,
    required this.fullRowsHeight,
    required this.expansion,
    this.isSideBySide = false,
    required this.onDayTap,
    required this.onFocus,
  });

  @override
  State<MonthPager> createState() => _MonthPagerState();
}

class _MonthPagerState extends State<MonthPager> {
  late final PageController _pages = PageController(
    initialPage: Dates.monthIndex(widget.focusedDay),
    keepPage: false,
  );
  bool _isFollowing = false;

  @override
  void didUpdateWidget(MonthPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!Dates.isSameMonth(oldWidget.focusedDay, widget.focusedDay)) {
      _afterBuild(_followFocusedDay);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _followFocusedDay() async {
    _isFollowing = true;
    await _goToPage(_pages, Dates.monthIndex(widget.focusedDay));
    _isFollowing = false;
  }

  void _onPageChanged(int page) {
    if (_isFollowing) return;

    final month = Dates.monthFromIndex(page);
    final today = Dates.today();
    widget.onFocus(Dates.isSameMonth(month, today) ? today : month);
  }

  @override
  Widget build(BuildContext context) {
    final firstWeekday = AppScope.of(context).settings.firstWeekday;

    return PageView.builder(
      controller: _pages,
      onPageChanged: _onPageChanged,
      itemBuilder: (context, page) {
        final month = Dates.monthFromIndex(page);
        final rows = Dates.gridRows(month, firstWeekday);
        final fullRowHeight = widget.fullRowsHeight / rows;

        return MonthGrid(
          month: month,
          firstDay: Dates.gridStart(month, firstWeekday),
          rows: rows,
          rowHeight: widget.isSideBySide
              ? math.max(widget.rowHeight, fullRowHeight)
              : widget.rowHeight +
                    (fullRowHeight - widget.rowHeight) * widget.expansion,
          expansion: widget.expansion,
          isSideBySide: widget.isSideBySide,
          selectedDay: widget.focusedDay,
          onDayTap: widget.onDayTap,
        );
      },
    );
  }
}

/// Ay ızgarası haftaya toplandığında haftalar arasında kaydırma.
class WeekPager extends StatefulWidget {
  final DateTime focusedDay;
  final double rowHeight;
  final ValueChanged<DateTime> onDayTap;
  final ValueChanged<DateTime> onFocus;

  const WeekPager({
    super.key,
    required this.focusedDay,
    required this.rowHeight,
    required this.onDayTap,
    required this.onFocus,
  });

  @override
  State<WeekPager> createState() => _WeekPagerState();
}

class _WeekPagerState extends State<WeekPager> {
  static const _middlePage = 10000;

  late final int _firstWeekday = AppScope.of(context).settings.firstWeekday;
  late final DateTime _anchor = _weekOf(widget.focusedDay);
  final _pages = PageController(initialPage: _middlePage, keepPage: false);
  bool _isFollowing = false;

  DateTime _weekOf(DateTime day) => Dates.startOfWeek(day, _firstWeekday);

  @override
  void didUpdateWidget(WeekPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusedDay != widget.focusedDay) {
      _afterBuild(_followFocusedDay);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _followFocusedDay() async {
    final weeks = Dates.daysBetween(_anchor, _weekOf(widget.focusedDay)) ~/ 7;

    _isFollowing = true;
    await _goToPage(_pages, _middlePage + weeks);
    _isFollowing = false;
  }

  void _onPageChanged(int page) {
    if (_isFollowing) return;

    final week = Dates.addDays(_anchor, (page - _middlePage) * 7);
    final offset = Dates.daysBetween(
      _weekOf(widget.focusedDay),
      widget.focusedDay,
    );
    widget.onFocus(Dates.addDays(week, offset));
  }

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: _pages,
      onPageChanged: _onPageChanged,
      itemBuilder: (context, page) => MonthGrid(
        month: widget.focusedDay,
        firstDay: Dates.addDays(_anchor, (page - _middlePage) * 7),
        rows: 1,
        rowHeight: widget.rowHeight,
        selectedDay: widget.focusedDay,
        onDayTap: widget.onDayTap,
      ),
    );
  }
}

/// Haftaların alt alta dizildiği gün ızgarası.
class MonthGrid extends StatelessWidget {
  static const horizontalPadding = 8.0;
  static const weekNumberWidth = 24.0;

  final DateTime month;
  final DateTime firstDay;
  final int rows;
  final double rowHeight;
  final double expansion;
  final bool isSideBySide;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onDayTap;

  const MonthGrid({
    super.key,
    required this.month,
    required this.firstDay,
    required this.rows,
    required this.rowHeight,
    this.expansion = 0,
    this.isSideBySide = false,
    required this.selectedDay,
    required this.onDayTap,
  });

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: horizontalPadding),
      // Satırlar toplandığında alta taşan kısım üst katmanda kırpılır.
      child: SingleChildScrollView(
        // Çok alçak ekranda haftalar sığmazsa ızgara kaydırılır.
        physics: isSideBySide ? null : const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            for (var row = 0; row < rows; row++)
              SizedBox(
                height: rowHeight,
                child: _WeekRow(
                  firstDay: Dates.addDays(firstDay, row * 7),
                  month: month,
                  height: rowHeight,
                  expansion: expansion,
                  isSideBySide: isSideBySide,
                  selectedDay: selectedDay,
                  showWeekNumber: scope.settings.showWeekNumbers,
                  store: scope.store,
                  onDayTap: onDayTap,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WeekRow extends StatelessWidget {
  /// Tam ekranda gün sayısının altında kalan ilk şeridin yeri.
  static const _lanesTop = 27.0;
  static const _laneHeight = 17.0;
  static const _laneGap = 2.0;

  final DateTime firstDay;
  final DateTime month;
  final double height;
  final double expansion;
  final bool isSideBySide;
  final DateTime selectedDay;
  final bool showWeekNumber;
  final CalendarStore store;
  final ValueChanged<DateTime> onDayTap;

  const _WeekRow({
    required this.firstDay,
    required this.month,
    required this.height,
    required this.expansion,
    required this.isSideBySide,
    required this.selectedDay,
    required this.showWeekNumber,
    required this.store,
    required this.onDayTap,
  });

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 0; i < 7; i++) Dates.addDays(firstDay, i)];

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: context.colors.line.withValues(
              alpha: context.colors.line.a * expansion,
            ),
          ),
        ),
      ),
      child: Row(
        children: [
          if (showWeekNumber) _buildWeekNumber(context),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final day in days) Expanded(child: _buildCell(day)),
                  ],
                ),
                if (expansion > 0.4)
                  IgnorePointer(
                    child: Opacity(
                      opacity: ((expansion - 0.4) / 0.6).clamp(0, 1),
                      child: _buildLanes(days),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekNumber(BuildContext context) => SizedBox(
    width: MonthGrid.weekNumberWidth,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: 14 - 6 * expansion),
        child: Text(
          '${Dates.weekNumber(firstDay, firstDay.weekday)}',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 10.5,
            height: 1,
            fontWeight: FontWeight.w600,
            color: context.colors.faint,
          ),
        ),
      ),
    ),
  );

  Widget _buildCell(DateTime day) {
    final events = store.eventsOn(day);
    final eventCount = store.eventCountOn(day);
    final isSelected = Dates.isSameDay(day, selectedDay);

    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        Dates.dayMonthWeekday(day),
        for (final event in events)
          if (event.isHoliday) event.title,
        if (eventCount > 0) '$eventCount etkinlik',
      ].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onDayTap(day),
        child: DayCell(
          day: day,
          events: events,
          isSelected: isSelected,
          isOutside: !Dates.isSameMonth(day, month),
          expansion: expansion,
          keepSelection: isSideBySide,
        ),
      ),
    );
  }

  /// Etkinlik başlıkları; çok günlü etkinlikler günler boyunca uzanır.
  Widget _buildLanes(List<DateTime> days) {
    final segments = layoutLanes(
      days.first,
      7,
      store.eventsBetween(days.first, days.last),
    );
    final capacity = math.max(
      0,
      ((height - _lanesTop) / (_laneHeight + _laneGap)).floor(),
    );

    // Sığmayan varsa son satır "+2" yazısına ayrılır.
    final visibleLanes = laneCount(segments) <= capacity
        ? capacity
        : math.max(0, capacity - 1);

    double topOf(int lane) => _lanesTop + lane * (_laneHeight + _laneGap);

    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = constraints.maxWidth / 7;

        return Stack(
          children: [
            for (final segment in segments)
              if (segment.lane < visibleLanes)
                Positioned(
                  left: segment.startColumn * columnWidth + 1.5,
                  width:
                      (segment.endColumn - segment.startColumn + 1) *
                          columnWidth -
                      3,
                  top: topOf(segment.lane),
                  height: _laneHeight,
                  child: _LaneChip(
                    segment: segment,
                    isFaded:
                        !segment.event.isMultiDay &&
                        !Dates.isSameMonth(segment.event.start, month),
                  ),
                ),
            for (var column = 0; column < 7; column++)
              if (segments
                      .where((s) => s.lane >= visibleLanes && s.covers(column))
                      .length
                  case final hidden when hidden > 0 && capacity > 0)
                Positioned(
                  left: column * columnWidth,
                  width: columnWidth,
                  top: topOf(visibleLanes),
                  height: _laneHeight,
                  child: Center(
                    child: Text(
                      '+$hidden',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: context.colors.muted,
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// Tam ekran ızgaradaki küçük etkinlik etiketi. Tüm gün ve çok günlü
/// etkinlikler dolu renkle, saatli etkinlikler açık tonla gösterilir.
class _LaneChip extends StatelessWidget {
  final LaneSegment segment;
  final bool isFaded;

  const _LaneChip({required this.segment, required this.isFaded});

  @override
  Widget build(BuildContext context) {
    final event = segment.event;
    final tone = context.eventTone(event);
    final isSolid = event.isAllDay || event.isMultiDay;
    const radius = Radius.circular(4);

    return Opacity(
      opacity: isFaded ? 0.45 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: isSolid ? tone.accent : tone.container,
          borderRadius: BorderRadius.horizontal(
            left: segment.continuesBefore ? Radius.zero : radius,
            right: segment.continuesAfter ? Radius.zero : radius,
          ),
        ),
        child: Text(
          event.title,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 10.5,
            height: 1.1,
            fontWeight: FontWeight.w600,
            color: isSolid ? tone.onAccent : tone.onContainer,
          ),
        ),
      ),
    );
  }
}
