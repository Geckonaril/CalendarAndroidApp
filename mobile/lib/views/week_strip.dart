import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../state/calendar_store.dart';
import '../state/settings_controller.dart';
import '../state/view_controller.dart';
import '../utils/dates.dart';
import '../widgets/day_cell.dart';

/// Gün görünümünün üstündeki hafta şeridi. Güne dokununca o güne,
/// yana kaydırınca önceki veya sonraki haftanın aynı gününe geçer.
class WeekStrip extends StatefulWidget {
  final CalendarViewController view;

  const WeekStrip({super.key, required this.view});

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  static const _middlePage = 10000;

  late final CalendarStore _store;
  late final SettingsController _settings;
  late final DateTime _anchor;
  final _pages = PageController(initialPage: _middlePage);

  /// Şerit, seçili gün değiştiği için mi kayıyor?
  bool _isFollowing = false;

  @override
  void initState() {
    super.initState();
    final scope = AppScope.of(context);
    _store = scope.store;
    _settings = scope.settings;
    _anchor = _weekOf(widget.view.focusedDay);
    widget.view.addListener(_followFocusedDay);
  }

  @override
  void dispose() {
    widget.view.removeListener(_followFocusedDay);
    _pages.dispose();
    super.dispose();
  }

  DateTime _weekOf(DateTime day) =>
      Dates.startOfWeek(day, _settings.firstWeekday);

  DateTime _firstDayOf(int page) =>
      Dates.addDays(_anchor, (page - _middlePage) * 7);

  int _pageOf(DateTime day) =>
      _middlePage + Dates.daysBetween(_anchor, _weekOf(day)) ~/ 7;

  Future<void> _followFocusedDay() async {
    if (!_pages.hasClients) return;

    final target = _pageOf(widget.view.focusedDay);
    final distance = (target - _pages.page!.round()).abs();
    if (distance == 0) return;

    _isFollowing = true;
    if (distance == 1) {
      await _pages.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _pages.jumpToPage(target);
    }
    _isFollowing = false;
  }

  void _onPageChanged(int page) {
    if (_isFollowing) return;

    final focused = widget.view.focusedDay;
    final offset = Dates.daysBetween(_weekOf(focused), focused);
    widget.view.jumpTo(Dates.addDays(_firstDayOf(page), offset));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: PageView.builder(
        controller: _pages,
        onPageChanged: _onPageChanged,
        itemBuilder: (context, page) {
          final firstDay = _firstDayOf(page);

          return ListenableBuilder(
            listenable: Listenable.merge([_store, widget.view]),
            builder: (context, _) => Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(child: _buildDay(Dates.addDays(firstDay, i))),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDay(DateTime day) {
    final isSelected = Dates.isSameDay(day, widget.view.focusedDay);

    return Semantics(
      button: true,
      selected: isSelected,
      label: Dates.dayMonthWeekday(day),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.view.jumpTo(day),
        child: Column(
          children: [
            SizedBox(height: 20, child: WeekdayLabel(weekday: day.weekday)),
            Expanded(
              child: DayCell(
                day: day,
                events: _store.eventsOn(day),
                isSelected: isSelected,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
