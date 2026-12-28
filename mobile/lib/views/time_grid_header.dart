import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import '../state/calendar_store.dart';
import '../state/settings_controller.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';
import '../utils/dates.dart';
import '../utils/event_layout.dart';
import '../widgets/event_details.dart';

/// Saat ızgarasının üstü: gün adları ve "tüm gün" etkinlikleri.
///
/// Izgarayla birlikte yatay kayar; iki sayfanın yüksekliği farklıysa
/// kaydırma sırasında aralarında yumuşak geçiş yapar.
class TimeGridHeader extends StatelessWidget {
  static const _labelHeight = 62.0;
  static const _laneHeight = 24.0;
  static const _laneGap = 3.0;

  /// Kapalıyken gösterilen en fazla satır; fazlası "+2" olarak yazılır.
  static const _collapsedLanes = 3;

  final PageController pages;
  final ValueNotifier<int> currentPage;
  final List<DateTime> Function(int page) daysOf;
  final CalendarStore store;
  final SettingsController settings;
  final double gutterWidth;
  final bool showDayLabels;
  final bool isExpanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<DateTime> onDayTap;

  const TimeGridHeader({
    super.key,
    required this.pages,
    required this.currentPage,
    required this.daysOf,
    required this.store,
    required this.settings,
    required this.gutterWidth,
    required this.showDayLabels,
    required this.isExpanded,
    required this.onToggleExpanded,
    required this.onDayTap,
  });

  double get _pageValue =>
      (pages.hasClients ? pages.page : null) ?? currentPage.value.toDouble();

  List<LaneSegment> _segmentsOf(List<DateTime> days) => layoutLanes(
    days.first,
    days.length,
    store
        .eventsBetween(days.first, days.last)
        .where((event) => event.belongsToAllDayRow),
  );

  int _visibleLanes(int total) =>
      isExpanded || total <= _collapsedLanes ? total : _collapsedLanes - 1;

  double _allDayHeight(int total) {
    if (total == 0) return showDayLabels ? 0 : 6;

    final visible = _visibleLanes(total);
    final rows = visible + (visible < total ? 1 : 0);
    return rows * (_laneHeight + _laneGap) + 6;
  }

  @override
  Widget build(BuildContext context) {
    final labelHeight = showDayLabels ? _labelHeight : 0.0;

    return AnimatedBuilder(
      animation: Listenable.merge([pages, currentPage, store]),
      builder: (context, _) {
        final value = _pageValue;
        final page = value.floor();
        final progress = value - page;

        final visiblePages = [page, if (progress > 0) page + 1];
        final segments = {
          for (final p in visiblePages) p: _segmentsOf(daysOf(p)),
        };
        final heights = [
          for (final p in visiblePages) _allDayHeight(laneCount(segments[p]!)),
        ];
        final allDayHeight = heights.length == 1
            ? heights.first
            : lerpDouble(heights.first, heights.last, progress)!;

        final canExpand = segments.values.any(
          (items) => laneCount(items) > _collapsedLanes,
        );

        return AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          curve: Curves.easeOutCubic,
          child: SizedBox(
            height: labelHeight + allDayHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: gutterWidth,
                  child: _buildGutter(context, labelHeight, canExpand),
                ),
                Expanded(
                  child: ClipRect(
                    child: Stack(
                      children: [
                        for (final p in visiblePages)
                          Positioned.fill(
                            key: ValueKey(p),
                            child: FractionalTranslation(
                              translation: Offset(p - value, 0),
                              child: _HeaderPage(
                                days: daysOf(p),
                                segments: segments[p]!,
                                visibleLanes: _visibleLanes(
                                  laneCount(segments[p]!),
                                ),
                                labelHeight: labelHeight,
                                laneHeight: _laneHeight,
                                laneGap: _laneGap,
                                onDayTap: onDayTap,
                                onShowMore: onToggleExpanded,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGutter(
    BuildContext context,
    double labelHeight,
    bool canExpand,
  ) {
    final style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: context.colors.faint,
    );

    final week = Dates.weekNumber(
      daysOf(currentPage.value).first,
      settings.firstWeekday,
    );

    return Stack(
      children: [
        if (showDayLabels && settings.showWeekNumbers)
          SizedBox(
            height: labelHeight,
            width: double.infinity,
            child: Center(
              child: Text(
                '$week.\nhafta',
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: style,
              ),
            ),
          ),
        if (canExpand)
          Positioned(
            bottom: 0,
            right: 0,
            child: IconButton(
              tooltip: isExpanded ? 'Daralt' : 'Tümünü göster',
              visualDensity: VisualDensity.compact,
              onPressed: onToggleExpanded,
              icon: Icon(
                isExpanded
                    ? Icons.unfold_less_rounded
                    : Icons.unfold_more_rounded,
                size: 19,
              ),
            ),
          ),
      ],
    );
  }
}

class _HeaderPage extends StatelessWidget {
  final List<DateTime> days;
  final List<LaneSegment> segments;
  final int visibleLanes;
  final double labelHeight;
  final double laneHeight;
  final double laneGap;
  final ValueChanged<DateTime> onDayTap;
  final VoidCallback onShowMore;

  const _HeaderPage({
    required this.days,
    required this.segments,
    required this.visibleLanes,
    required this.labelHeight,
    required this.laneHeight,
    required this.laneGap,
    required this.onDayTap,
    required this.onShowMore,
  });

  double _laneTop(int lane) => labelHeight + lane * (laneHeight + laneGap);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = constraints.maxWidth / days.length;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (labelHeight > 0)
              for (final (column, day) in days.indexed)
                Positioned(
                  left: column * columnWidth,
                  width: columnWidth,
                  top: 0,
                  height: labelHeight,
                  child: _DayLabel(day: day, onTap: () => onDayTap(day)),
                ),
            for (final segment in segments)
              if (segment.lane < visibleLanes)
                Positioned(
                  key: ValueKey(segment.event.key),
                  left: segment.startColumn * columnWidth + 2,
                  width:
                      (segment.endColumn - segment.startColumn + 1) *
                          columnWidth -
                      4,
                  top: _laneTop(segment.lane),
                  height: laneHeight,
                  child: AllDayChip(
                    segment: segment,
                    fontSize: days.length == 7 ? 11 : 12.5,
                    onTap: () => showEventDetails(context, segment.event),
                  ),
                ),
            for (var column = 0; column < days.length; column++)
              if (_hiddenCount(column) case final count when count > 0)
                Positioned(
                  left: column * columnWidth,
                  width: columnWidth,
                  top: _laneTop(visibleLanes),
                  height: laneHeight,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: onShowMore,
                    child: Center(
                      child: Text(
                        '+$count',
                        style: context.text.labelMedium?.copyWith(
                          color: context.colors.muted,
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  int _hiddenCount(int column) => segments
      .where(
        (segment) => segment.lane >= visibleLanes && segment.covers(column),
      )
      .length;
}

class _DayLabel extends StatelessWidget {
  final DateTime day;
  final VoidCallback onTap;

  const _DayLabel({required this.day, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isToday = Dates.isToday(day);

    return Semantics(
      button: true,
      label: '${Dates.dayMonthWeekday(day)}, gün görünümünü aç',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              Dates.weekdayShort(day.weekday),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isToday ? context.scheme.primary : context.colors.muted,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 32,
              height: 32,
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
                  fontSize: 17,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: isToday
                      ? context.scheme.onPrimary
                      : Dates.isWeekend(day)
                      ? context.colors.muted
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

/// Tüm gün süren veya birden çok güne yayılan etkinlik şeridi.
/// Önceki/sonraki sayfaya taşan ucun köşesi yuvarlatılmaz.
class AllDayChip extends StatelessWidget {
  final LaneSegment segment;
  final double fontSize;
  final VoidCallback? onTap;

  const AllDayChip({
    super.key,
    required this.segment,
    required this.fontSize,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final CalendarEvent event = segment.event;
    final tone = context.eventTone(event);
    final radius = Radius.circular(math.min(7, fontSize / 2 + 1));

    return Opacity(
      opacity: event.isPast ? 0.62 : 1,
      child: Material(
        color: tone.accent,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.horizontal(
          left: segment.continuesBefore ? Radius.zero : radius,
          right: segment.continuesAfter ? Radius.zero : radius,
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: fontSize / 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                event.title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  fontSize: fontSize,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  color: tone.onAccent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
