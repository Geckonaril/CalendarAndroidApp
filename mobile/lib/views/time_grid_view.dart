import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../models/calendar_event.dart';
import '../state/calendar_store.dart';
import '../state/settings_controller.dart';
import '../state/view_controller.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import '../utils/event_layout.dart';
import '../widgets/event_actions.dart';
import '../widgets/event_details.dart';
import 'time_grid_blocks.dart';
import 'time_grid_header.dart';
import 'week_strip.dart';

/// Gün, 3 gün ve hafta görünümleri: saatlerin alt alta,
/// günlerin yan yana dizildiği ızgara.
///
/// - Yatay kaydırma önceki/sonraki güne veya haftaya geçer.
/// - Boş saate dokununca taslak çıkar, taslağa dokununca form açılır.
/// - Etkinliğe basılı tutup sürükleyince 15 dakikalık adımlarla taşınır.
/// - İki parmakla saat aralığı yakınlaşır veya uzaklaşır.
class TimeGridView extends StatefulWidget {
  final CalendarViewController view;
  final int dayCount;

  /// Mini takvim açıkken gün görünümünün hafta şeridi gizlenir;
  /// aynı hafta iki kez gösterilmez.
  final bool showWeekStrip;

  const TimeGridView({
    super.key,
    required this.view,
    required this.dayCount,
    this.showWeekStrip = true,
  });

  @override
  State<TimeGridView> createState() => _TimeGridViewState();
}

/// İki parmak hareketinin başladığı andaki durum.
typedef _Pinch = ({
  double distance,
  double focalY,
  double hourHeight,
  double offset,
});

/// Taşınmakta olan etkinlik ve bırakılırsa geleceği yer.
typedef _Drag = ({CalendarEvent event, CalendarEvent preview});

class _TimeGridViewState extends State<TimeGridView> {
  /// Geriye doğru da kaydırılabilsin diye sayfalar ortadan başlar.
  static const _middlePage = 10000;

  static const _gutterWidth = 54.0;

  /// İlk saat çizgisinin üstündeki boşluk; "00:00" yazısı sığsın diye.
  static const _topPadding = 14.0;

  static const _minHourHeight = 40.0;
  static const _maxHourHeight = 132.0;

  late final CalendarStore _store;
  late final SettingsController _settings;
  late final ScrollController _vertical;
  late final Timer _clock;

  final _pages = PageController(initialPage: _middlePage);
  final _page = ValueNotifier(_middlePage);
  final _now = ValueNotifier(DateTime.now());
  final _draft = ValueNotifier<DateTime?>(null);
  final _drag = ValueNotifier<_Drag?>(null);
  final _gridKey = GlobalKey();
  final _viewportKey = GlobalKey();

  /// [_middlePage] sayfasının ilk günü.
  late DateTime _anchor;
  late int _seenJumpCount;
  bool _isJumping = false;
  bool _isAllDayExpanded = false;

  final _pointers = <int, Offset>{};
  _Pinch? _pinch;

  /// Parmağın, tutulan etkinliğin başlangıcına uzaklığı (dakika).
  double _grabMinutes = 0;
  Offset _dragPointer = Offset.zero;
  Timer? _autoScroll;

  CalendarViewController get _view => widget.view;

  @override
  void initState() {
    super.initState();

    final scope = AppScope.of(context);
    _store = scope.store;
    _settings = scope.settings;

    _anchor = _pageStartFor(_view.focusedDay);
    _seenJumpCount = _view.jumpCount;
    _view.addListener(_onViewChanged);

    _vertical = ScrollController(
      initialScrollOffset: _view.gridOffset ?? _suggestedOffset(),
    )..addListener(() => _view.gridOffset = _vertical.offset);

    _clock = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _now.value = DateTime.now(),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _watchPage());
  }

  @override
  void dispose() {
    _view.removeListener(_onViewChanged);
    _clock.cancel();
    _autoScroll?.cancel();
    _pages.dispose();
    _vertical.dispose();
    _page.dispose();
    _now.dispose();
    _draft.dispose();
    _drag.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // Sayfalar ve günler

  DateTime _pageStartFor(DateTime day) => widget.dayCount == 7
      ? Dates.startOfWeek(day, _settings.firstWeekday)
      : Dates.dateOnly(day);

  DateTime _firstDayOf(int page) =>
      Dates.addDays(_anchor, (page - _middlePage) * widget.dayCount);

  List<DateTime> _daysOf(int page) => [
    for (var i = 0; i < widget.dayCount; i++)
      Dates.addDays(_firstDayOf(page), i),
  ];

  void _watchPage() {
    if (!mounted) return;
    final days = _daysOf(_page.value);
    _store.watch(days.first, days.last);
  }

  void _onPageChanged(int page) {
    _page.value = page;
    _draft.value = null;
    _watchPage();
    if (!_isJumping) _syncFocus();
  }

  /// Kullanıcı kaydırınca odaklanan günü görünen sayfaya taşır.
  void _syncFocus() {
    final days = _daysOf(_page.value);
    final focused = _view.focusedDay;
    if (days.contains(focused)) return;

    final today = days.where(Dates.isToday).firstOrNull;
    final sameWeekday = days
        .where((day) => day.weekday == focused.weekday)
        .firstOrNull;

    _view.focus(today ?? sameWeekday ?? days.first);
  }

  void _onViewChanged() {
    if (_view.jumpCount == _seenJumpCount) return;
    _seenJumpCount = _view.jumpCount;
    _goTo(_view.focusedDay);
  }

  Future<void> _goTo(DateTime day) async {
    _draft.value = null;

    final offset = Dates.daysBetween(_anchor, day);
    final target = _middlePage + (offset / widget.dayCount).floor();

    if (widget.dayCount == 3 && _firstDayOf(target) != day) {
      // 3 gün görünümü seçilen günden başlar; sayfalar yeniden hizalanır.
      setState(() => _anchor = day);
      _pages.jumpToPage(_middlePage);
      _page.value = _middlePage;
      _watchPage();
    } else if (target != _page.value) {
      _isJumping = true;
      if ((target - _page.value).abs() <= 2) {
        await _pages.animateToPage(
          target,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      } else {
        _pages.jumpToPage(target);
      }
      _isJumping = false;

      if (!mounted) return;
      _syncFocus();
    }

    if (Dates.isToday(day) && _vertical.hasClients) {
      unawaited(
        _vertical.animateTo(
          math.min(_suggestedOffset(), _vertical.position.maxScrollExtent),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  /// Bugün görünüyorsa iki saat öncesi, değilse sabah saatleri.
  /// Tam saate yuvarlanır ki en üstteki saat yazısı kesilmesin.
  double _suggestedOffset() {
    final hasToday = _daysOf(_page.value).any(Dates.isToday);
    final hour = hasToday ? DateTime.now().hour - 2 : 7;

    return math.max(0, hour) * _view.hourHeight;
  }

  double _gridHeight(double bottomInset) =>
      _topPadding + 24 * _view.hourHeight + bottomInset + 16;

  double _yOf(num minutes) => _topPadding + minutes / 60 * _view.hourHeight;

  // ---------------------------------------------------------------
  // Boş saate dokunma

  void _onGridTap(Offset globalPosition) {
    final (:column, :minute) = _locate(globalPosition);
    final day = _daysOf(_page.value)[column];
    final slot = (minute.clamp(0, 24 * 60 - 30) ~/ 30) * 30;

    HapticFeedback.selectionClick();
    _draft.value = DateTime(day.year, day.month, day.day, 0, slot);
  }

  Future<void> _openDraft(DateTime start) async {
    await EventActions(context).create(start: start);
    if (mounted) _draft.value = null;
  }

  /// Ekrandaki noktanın hangi güne ve dakikaya denk geldiğini bulur.
  ({int column, double minute}) _locate(Offset globalPosition) {
    final box = _gridKey.currentContext!.findRenderObject()! as RenderBox;
    final position = box.globalToLocal(globalPosition);
    final column = position.dx / (box.size.width / widget.dayCount);

    return (
      column: column.floor().clamp(0, widget.dayCount - 1),
      minute: (position.dy - _topPadding) / _view.hourHeight * 60,
    );
  }

  // ---------------------------------------------------------------
  // Etkinliği sürükleyip taşıma

  void _startDrag(CalendarEvent event, Offset globalPosition) {
    final (:column, :minute) = _locate(globalPosition);
    final start = event.start;

    _grabMinutes =
        column * Duration.minutesPerDay +
        minute -
        (Dates.daysBetween(_firstDayOf(_page.value), start) *
                Duration.minutesPerDay +
            start.hour * 60 +
            start.minute);

    HapticFeedback.mediumImpact();
    _draft.value = null;
    _dragPointer = globalPosition;

    // Sürükleme boyunca ızgaranın kendi kaydırması kapanır.
    setState(() => _drag.value = (event: event, preview: event));

    _autoScroll = Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _scrollNearEdges(),
    );
  }

  void _updateDrag(Offset globalPosition) {
    final drag = _drag.value;
    if (drag == null) return;

    _dragPointer = globalPosition;

    final (:column, :minute) = _locate(globalPosition);
    final minutes = Dates.snapMinutes(
      column * Duration.minutesPerDay + minute - _grabMinutes,
    ).clamp(0, widget.dayCount * Duration.minutesPerDay - 15);

    final day = Dates.addDays(
      _firstDayOf(_page.value),
      minutes ~/ Duration.minutesPerDay,
    );
    final start = DateTime(
      day.year,
      day.month,
      day.day,
      0,
      minutes % Duration.minutesPerDay,
    );

    if (start == drag.preview.start) return;

    HapticFeedback.selectionClick();
    _drag.value = (
      event: drag.event,
      preview: drag.event.moveTo(start, start.add(drag.event.duration)),
    );
  }

  void _endDrag({bool cancelled = false}) {
    final drag = _drag.value;
    _autoScroll?.cancel();
    if (drag == null) return;

    setState(() => _drag.value = null);

    if (!cancelled && drag.preview.start != drag.event.start) {
      EventActions(context).move(drag.event, drag.preview);
    }
  }

  /// Parmak görünür alanın kenarına yaklaşınca ızgarayı kaydırır.
  void _scrollNearEdges() {
    const edge = 72.0;

    final box = _viewportKey.currentContext!.findRenderObject()! as RenderBox;
    final y = box.globalToLocal(_dragPointer).dy;
    final bottom =
        box.size.height - MediaQuery.paddingOf(context).bottom - edge;

    final speed = y < edge
        ? (y - edge) / 7
        : y > bottom
        ? (y - bottom) / 7
        : 0.0;
    if (speed == 0) return;

    final position = _vertical.position;
    final target = (position.pixels + speed).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );

    if (target != position.pixels) {
      _vertical.jumpTo(target);
      _updateDrag(_dragPointer);
    }
  }

  // ---------------------------------------------------------------
  // İki parmakla yakınlaştırma

  void _onPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length != 2 || _drag.value != null) return;

    final [first, second] = _pointers.values.toList();

    // Başlamış olan tek parmak kaydırmaları durdurulur.
    _vertical.jumpTo(_vertical.offset);
    _pages.jumpTo(_pages.offset);
    _draft.value = null;

    setState(() {
      _pinch = (
        distance: math.max(48, (first - second).distance),
        focalY: (first.dy + second.dy) / 2,
        hourHeight: _view.hourHeight,
        offset: _vertical.offset,
      );
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;

    final pinch = _pinch;
    if (pinch == null || _pointers.length < 2) return;

    final [first, second, ...] = _pointers.values.toList();
    final height =
        (pinch.hourHeight * (first - second).distance / pinch.distance).clamp(
          _minHourHeight,
          _maxHourHeight,
        );

    // Parmakların ortasındaki saat yerinde kalır.
    final focalY = (first.dy + second.dy) / 2;
    final offset =
        (pinch.offset + pinch.focalY - _topPadding) *
            height /
            pinch.hourHeight +
        _topPadding -
        focalY;

    setState(() => _view.hourHeight = height);

    final maxOffset =
        _gridHeight(MediaQuery.paddingOf(context).bottom) -
        _vertical.position.viewportDimension;
    _vertical.jumpTo(offset.clamp(0, math.max(0, maxOffset)));
  }

  void _onPointerEnd(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pinch != null && _pointers.length < 2) {
      setState(() => _pinch = null);
    }
  }

  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final isLocked = _pinch != null || _drag.value != null;
    const locked = NeverScrollableScrollPhysics();

    return Column(
      children: [
        if (widget.dayCount == 1)
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: widget.showWeekStrip
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: WeekStrip(view: _view),
                  )
                : const SizedBox(width: double.infinity),
          ),
        TimeGridHeader(
          pages: _pages,
          currentPage: _page,
          daysOf: _daysOf,
          store: _store,
          settings: _settings,
          gutterWidth: _gutterWidth,
          showDayLabels: widget.dayCount > 1,
          isExpanded: _isAllDayExpanded,
          onToggleExpanded: () =>
              setState(() => _isAllDayExpanded = !_isAllDayExpanded),
          onDayTap: (day) => _view.jumpTo(day, type: CalendarViewType.day),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: ColoredBox(
              color: context.colors.sheet,
              child: Listener(
                key: _viewportKey,
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerEnd,
                onPointerCancel: _onPointerEnd,
                child: SingleChildScrollView(
                  controller: _vertical,
                  physics: isLocked ? locked : const ClampingScrollPhysics(),
                  child: SizedBox(
                    height: _gridHeight(bottomInset),
                    child: Row(
                      children: [
                        SizedBox(
                          width: _gutterWidth,
                          child: ListenableBuilder(
                            listenable: Listenable.merge([_now, _page]),
                            builder: (context, _) => HourGutter(
                              hourHeight: _view.hourHeight,
                              topPadding: _topPadding,
                              now: _daysOf(_page.value).any(Dates.isToday)
                                  ? _now.value
                                  : null,
                            ),
                          ),
                        ),
                        Expanded(
                          child: PageView.builder(
                            key: _gridKey,
                            controller: _pages,
                            physics: isLocked ? locked : null,
                            onPageChanged: _onPageChanged,
                            itemBuilder: (context, page) =>
                                _buildPage(_daysOf(page)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPage(List<DateTime> days) {
    final hasToday = days.any(Dates.isToday);

    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) => _onGridTap(details.globalPosition),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columnWidth = constraints.maxWidth / days.length;

            return ListenableBuilder(
              listenable: _store,
              builder: (context, _) => Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: TimeGridPainter(
                        days: days,
                        hourHeight: _view.hourHeight,
                        topPadding: _topPadding,
                        lineColor: context.colors.line,
                        weekendColor: context.colors.weekend,
                      ),
                    ),
                  ),
                  // Diğer günlerdeki soluk çizgi etkinliklerin altında kalır.
                  if (hasToday)
                    _buildAtNow(
                      height: 1,
                      child: ColoredBox(
                        color: context.colors.now.withValues(alpha: 0.28),
                      ),
                    ),
                  for (final (column, day) in days.indexed)
                    ..._buildEvents(day, column * columnWidth, columnWidth),
                  ValueListenableBuilder(
                    valueListenable: _draft,
                    builder: (context, start, _) =>
                        _buildDraft(days, start, columnWidth),
                  ),
                  if (hasToday)
                    _buildAtNow(
                      height: 10,
                      child: NowLine(
                        column: days.indexWhere(Dates.isToday),
                        columnCount: days.length,
                      ),
                    ),
                  ValueListenableBuilder(
                    valueListenable: _drag,
                    builder: (context, drag, _) => drag == null
                        ? const SizedBox.shrink()
                        : _buildDragPreview(days, drag.preview, columnWidth),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Şu anki saatin hizasında duran ve zamanla aşağı kayan katman.
  Widget _buildAtNow({required double height, required Widget child}) =>
      ValueListenableBuilder(
        valueListenable: _now,
        child: child,
        builder: (context, now, child) => Positioned(
          left: 0,
          right: 0,
          top: _yOf(now.hour * 60 + now.minute) - height / 2,
          height: height,
          child: child!,
        ),
      );

  Iterable<Widget> _buildEvents(DateTime day, double left, double width) {
    final timed = _store
        .eventsOn(day)
        .where((event) => !event.belongsToAllDayRow);

    // Dolu günlerde de boş alana dokunulabilsin diye sağda pay bırakılır.
    final usableWidth = width - (widget.dayCount == 1 ? 14 : 4);
    final minimumMinutes = (24 / _view.hourHeight * 60).ceil();

    return layoutTimedEvents(day, timed, minimumMinutes: minimumMinutes).map((
      slot,
    ) {
      final event = slot.event;
      final slotWidth = math.max(0.0, slot.width * usableWidth - 2);
      final height =
          (slot.endMinute - slot.startMinute) / 60 * _view.hourHeight;

      return Positioned(
        key: ValueKey('${event.key}/${Dates.dayNumber(day)}'),
        left: left + 2 + slot.left * usableWidth,
        width: slotWidth,
        top: _yOf(slot.startMinute) + 1,
        height: math.max(0, height - 2),
        child: GestureDetector(
          onTap: () => showEventDetails(context, event),
          onLongPressStart: (details) =>
              _startDrag(event, details.globalPosition),
          onLongPressMoveUpdate: (details) =>
              _updateDrag(details.globalPosition),
          onLongPressEnd: (_) => _endDrag(),
          onLongPressCancel: () => _endDrag(cancelled: true),
          child: ValueListenableBuilder(
            valueListenable: _drag,
            builder: (context, drag, child) => Opacity(
              opacity: drag?.event.key == event.key ? 0.35 : 1,
              child: child,
            ),
            child: TimedEventBlock(
              event: event,
              width: slotWidth,
              height: height - 2,
            ),
          ),
        ),
      );
    });
  }

  Widget _buildDraft(List<DateTime> days, DateTime? start, double columnWidth) {
    final column = start == null
        ? -1
        : days.indexWhere((day) => Dates.isSameDay(day, start));
    if (start == null || column == -1) return const SizedBox.shrink();

    final duration = _settings.defaultDuration;

    return Positioned(
      left: column * columnWidth + 2,
      width: columnWidth - 4,
      top: _yOf(start.hour * 60 + start.minute) + 1,
      height: math.max(26, duration / 60 * _view.hourHeight - 2),
      child: DraftBlock(
        start: start,
        width: columnWidth,
        onTap: () => _openDraft(start),
      ),
    );
  }

  Widget _buildDragPreview(
    List<DateTime> days,
    CalendarEvent preview,
    double columnWidth,
  ) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (column, day) in days.indexed)
              if (preview.occursOn(day))
                for (final slot in layoutTimedEvents(day, [
                  preview,
                ], minimumMinutes: 15))
                  Positioned(
                    left: column * columnWidth + 1,
                    width: columnWidth - 2,
                    top: _yOf(slot.startMinute) + 1,
                    height: math.max(
                      24,
                      (slot.endMinute - slot.startMinute) /
                              60 *
                              _view.hourHeight -
                          2,
                    ),
                    child: TimedEventBlock(
                      event: preview,
                      width: columnWidth,
                      height:
                          (slot.endMinute - slot.startMinute) /
                          60 *
                          _view.hourHeight,
                      isFloating: true,
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
