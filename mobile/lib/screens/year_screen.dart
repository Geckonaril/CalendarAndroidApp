import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../state/calendar_store.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';

/// Yıl görünümü: on iki ay bir arada. Etkinliği olan günler,
/// yoğunluğuna göre renklenir. Seçilen ayla kapanır.
class YearScreen extends StatefulWidget {
  final DateTime initialMonth;

  const YearScreen({super.key, required this.initialMonth});

  @override
  State<YearScreen> createState() => _YearScreenState();
}

class _YearScreenState extends State<YearScreen> {
  static const _firstYear = 1970;
  static const _lastYear = 2100;

  late final CalendarStore _store = AppScope.of(context).store;
  late int _year = widget.initialMonth.year;
  late final _pages = PageController(initialPage: _year - _firstYear);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchYear());
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _watchYear() {
    if (mounted) _store.watch(DateTime(_year), DateTime(_year, 12));
  }

  void _onPageChanged(int page) {
    setState(() => _year = _firstYear + page);
    _watchYear();
  }

  void _goToThisYear() => _pages.animateToPage(
    DateTime.now().year - _firstYear,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final isThisYear = _year == DateTime.now().year;

    return Scaffold(
      appBar: AppBar(
        title: Text('$_year'),
        actions: [
          if (!isThisYear)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: _goToThisYear,
                child: const Text('Bu yıl'),
              ),
            ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        onPageChanged: _onPageChanged,
        itemCount: _lastYear - _firstYear + 1,
        itemBuilder: (context, page) => _YearPage(
          year: _firstYear + page,
          selectedMonth: widget.initialMonth,
          onMonthTap: (month) => Navigator.pop(context, month),
        ),
      ),
    );
  }
}

class _YearPage extends StatelessWidget {
  final int year;
  final DateTime selectedMonth;
  final ValueChanged<DateTime> onMonthTap;

  const _YearPage({
    required this.year,
    required this.selectedMonth,
    required this.onMonthTap,
  });

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 640 ? 4 : 3;
        final rows = 12 ~/ columns;
        final bottom = MediaQuery.paddingOf(context).bottom + 12;
        final height = math.max(
          148.0,
          (constraints.maxHeight - bottom - 4) / rows,
        );

        return ListenableBuilder(
          listenable: scope.store,
          builder: (context, _) => GridView.builder(
            padding: EdgeInsets.fromLTRB(12, 4, 12, bottom),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: height,
            ),
            itemCount: 12,
            itemBuilder: (context, index) => _MiniMonth(
              month: DateTime(year, index + 1),
              isSelected: Dates.isSameMonth(
                DateTime(year, index + 1),
                selectedMonth,
              ),
              firstWeekday: scope.settings.firstWeekday,
              store: scope.store,
              onTap: onMonthTap,
            ),
          ),
        );
      },
    );
  }
}

class _MiniMonth extends StatelessWidget {
  final DateTime month;
  final bool isSelected;
  final int firstWeekday;
  final CalendarStore store;
  final ValueChanged<DateTime> onTap;

  const _MiniMonth({
    required this.month,
    required this.isSelected,
    required this.firstWeekday,
    required this.store,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrent = Dates.isSameMonth(month, DateTime.now());

    return Semantics(
      button: true,
      label: Dates.monthYear(month),
      excludeSemantics: true,
      child: Material(
        color: isSelected ? context.colors.sheet : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap(month),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 8, 7, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 6),
                  child: Text(
                    Dates.monthName(month),
                    textScaler: TextScaler.noScaling,
                    style: context.text.titleSmall?.copyWith(
                      color: isCurrent ? context.scheme.primary : null,
                    ),
                  ),
                ),
                Expanded(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _MiniMonthPainter(
                      month: month,
                      firstWeekday: firstWeekday,
                      counts: [
                        for (var d = 1; d <= Dates.daysInMonth(month); d++)
                          store.eventCountOn(
                            DateTime(month.year, month.month, d),
                          ),
                      ],
                      holidays: {
                        for (var d = 1; d <= Dates.daysInMonth(month); d++)
                          if (store
                              .eventsOn(DateTime(month.year, month.month, d))
                              .any((event) => event.isHoliday))
                            d,
                      },
                      textColor: context.scheme.onSurface,
                      holidayColor: context.colors.holiday,
                      accentColor: context.scheme.primary,
                      onAccentColor: context.scheme.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMonthPainter extends CustomPainter {
  final DateTime month;
  final int firstWeekday;
  final List<int> counts;
  final Set<int> holidays;
  final Color textColor;
  final Color holidayColor;
  final Color accentColor;
  final Color onAccentColor;

  const _MiniMonthPainter({
    required this.month,
    required this.firstWeekday,
    required this.counts,
    required this.holidays,
    required this.textColor,
    required this.holidayColor,
    required this.accentColor,
    required this.onAccentColor,
  });

  /// Rakamlar her karede yeniden ölçülmesin diye saklanır.
  static final Map<(int, Color, bool), TextPainter> _digits = {};

  static TextPainter _digit(int day, Color color, bool isBold) =>
      _digits.putIfAbsent(
        (day, color, isBold),
        () => TextPainter(
          text: TextSpan(
            text: '$day',
            style: TextStyle(
              fontSize: 9.5,
              height: 1,
              color: color,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );

  @override
  void paint(Canvas canvas, Size size) {
    final cellWidth = size.width / 7;
    final cellHeight = math.min(size.height / 6, cellWidth * 1.25);
    final radius = math.min(cellWidth, cellHeight) / 2 - 0.5;

    final leading = Dates.daysBetween(
      Dates.gridStart(month, firstWeekday),
      month,
    );
    final now = DateTime.now();
    final today = Dates.isSameMonth(month, now) ? now.day : null;

    for (var day = 1; day <= counts.length; day++) {
      final cell = leading + day - 1;
      final center = Offset(
        (cell % 7 + 0.5) * cellWidth,
        (cell ~/ 7 + 0.5) * cellHeight,
      );
      final isToday = day == today;
      final count = counts[day - 1];

      if (isToday || count > 0) {
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = isToday
                ? accentColor
                : accentColor.withValues(alpha: math.min(0.14 * count, 0.45)),
        );
      }

      final text = _digit(
        day,
        isToday
            ? onAccentColor
            : holidays.contains(day)
            ? holidayColor
            : textColor,
        isToday,
      );
      text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(_MiniMonthPainter oldDelegate) => true;
}
