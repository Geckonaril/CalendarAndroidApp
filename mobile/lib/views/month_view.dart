import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../state/calendar_store.dart';
import '../state/settings_controller.dart';
import '../state/view_controller.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import '../widgets/day_cell.dart';
import 'day_sheet.dart';
import 'month_grid.dart';

/// Ay görünümü. Izgaranın üç hâli vardır:
///
/// - **Ay**: etkinlik noktalı ızgara, altında seçili günün listesi.
/// - **Hafta**: liste yukarı kaydırılınca ızgara tek haftaya toplanır.
/// - **Tam ekran**: aşağı çekilince etkinlik başlıkları görünür.
///
/// Geniş ekranda bunların yerine ızgara ve günün listesi yan yana durur.
class MonthView extends StatefulWidget {
  final CalendarViewController view;

  const MonthView({super.key, required this.view});

  @override
  State<MonthView> createState() => _MonthViewState();
}

class _MonthViewState extends State<MonthView>
    with SingleTickerProviderStateMixin {
  static const _rowHeight = 50.0;
  static const _weekdayHeight = 28.0;
  static const _animationDuration = Duration(milliseconds: 280);

  /// Yan yana yerleşim: gereken en az genişlik, gün hücresinin
  /// sığdığı ve etkinlik başlıklarının sığdığı satır yükseklikleri.
  static const _sideBySideWidth = 480.0;
  static const _minRowHeight = 42.0;
  static const _titledRowHeight = 64.0;

  late final CalendarStore _store;
  late final SettingsController _settings;

  final _scroll = ScrollController();

  /// 0: ay + liste, 1: tam ekran ızgara.
  late final AnimationController _expansion;

  /// Izgaranın satır sayısı. Hafta hâlindeyken değiştirilmez; aksi
  /// halde listenin kaydırma konumu kayardı.
  late int _rows;

  /// Tam ekrana açılırken parmağın alacağı yol (yerleşimde hesaplanır).
  double _expansionTravel = 0;

  bool _isSideBySide = false;

  CalendarViewController get _view => widget.view;

  /// Aydan haftaya toplanırken kaydırılan yükseklik.
  double get _collapseExtent => (_rows - 1) * _rowHeight;

  @override
  void initState() {
    super.initState();
    final scope = AppScope.of(context);
    _store = scope.store;
    _settings = scope.settings;

    _expansion = AnimationController(vsync: this, duration: _animationDuration);

    _rows = _rowsOf(_view.focusedDay);
    _view.addListener(_onFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchMonth());
  }

  @override
  void dispose() {
    _view.removeListener(_onFocusChanged);
    _expansion.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int _rowsOf(DateTime month) => Dates.gridRows(month, _settings.firstWeekday);

  void _watchMonth() {
    if (mounted) _store.watch(_view.focusedDay, _view.focusedDay);
  }

  void _onFocusChanged() {
    _watchMonth();
    _syncRows();
  }

  /// Izgara tamamen açıkken satır sayısını gösterilen aya uydurur.
  void _syncRows() {
    final rows = _rowsOf(_view.focusedDay);
    final isOpen = !_scroll.hasClients || _scroll.offset <= 0;

    if (rows != _rows && isOpen) setState(() => _rows = rows);
  }

  void _selectDay(DateTime day) {
    HapticFeedback.selectionClick();

    if (!_isSideBySide && _expansion.value > 0.5) {
      // Tam ekranda güne dokununca o günün listesi açılır.
      _view.focus(day);
      _expansion.animateTo(0, curve: Curves.easeOutCubic);
    } else if (Dates.isSameDay(day, _view.focusedDay)) {
      _view.jumpTo(day, type: CalendarViewType.day);
    } else {
      _view.focus(day);
    }
  }

  void _toggleExpansion() {
    if (_scroll.offset > 0) {
      _scroll.animateTo(
        0,
        duration: _animationDuration,
        curve: Curves.easeOutCubic,
      );
    } else {
      _expansion.animateTo(
        _expansion.value > 0.5 ? 0 : 1,
        curve: Curves.easeOutCubic,
      );
    }
  }

  // ---------------------------------------------------------------
  // Sürükleme: önce tam ekran açılıp kapanır, artan hareket listeyi kaydırır.

  double _consumeDrag(double pixels, double delta) {
    if (_expansionTravel <= 0) return delta;

    if (delta < 0 && _expansion.value > 0) {
      final next = _expansion.value + delta / _expansionTravel;
      _expansion.value = math.max(0, next);
      return next < 0 ? next * _expansionTravel : 0;
    }

    if (delta > 0 && pixels <= 0) {
      _expansion.value = math.min(
        1,
        _expansion.value + delta / _expansionTravel,
      );
      return 0;
    }

    return delta;
  }

  /// Parmak kalkınca yarım kalan açılmayı tamamlar.
  /// Tamamlanacak bir hareket varsa true döner.
  bool _settleExpansion(double velocity) {
    if (_expansion.isAnimating) return true;

    final value = _expansion.value;
    if (value <= 0 || value >= 1) return false;

    // Aşağı doğru hareketin hızı negatiftir.
    final opens = velocity < -250 || (velocity < 250 && value > 0.3);
    _expansion.animateTo(opens ? 1 : 0, curve: Curves.easeOutCubic);
    return true;
  }

  bool _onScrollEnd(ScrollEndNotification notification) {
    if (notification.depth == 0) _syncRows();
    return false;
  }

  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      _isSideBySide =
          width >= _sideBySideWidth && width > constraints.maxHeight * 0.75;

      return _isSideBySide ? _buildSideBySide(width) : _buildStacked();
    },
  );

  Widget _buildSideBySide(double width) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Column(
          children: [
            SizedBox(height: _weekdayHeight, child: _buildWeekdays()),
            Expanded(child: _buildFullGrid()),
          ],
        ),
      ),
      SizedBox(
        width: (width * 0.36).clamp(210.0, 380.0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.sheet,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: _view,
              builder: (context, _) => DaySheet(day: _view.focusedDay),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _buildFullGrid() => LayoutBuilder(
    builder: (context, constraints) {
      final height =
          constraints.maxHeight - MediaQuery.paddingOf(context).bottom;

      return ListenableBuilder(
        listenable: Listenable.merge([_view, _store]),
        builder: (context, _) => MonthPager(
          focusedDay: _view.focusedDay,
          rowHeight: _minRowHeight,
          fullRowsHeight: height,
          expansion: height / 6 >= _titledRowHeight ? 1 : 0,
          isSideBySide: true,
          onDayTap: _selectDay,
          onFocus: _view.focus,
        ),
      );
    },
  );

  Widget _buildStacked() {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Column(
      children: [
        SizedBox(height: _weekdayHeight, child: _buildWeekdays()),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => TweenAnimationBuilder<double>(
              tween: Tween(end: _rows.toDouble()),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (context, rows, _) => AnimatedBuilder(
                animation: _expansion,
                builder: (context, _) => _buildScrollView(
                  height: constraints.maxHeight,
                  rows: rows,
                  bottomInset: bottomInset,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeekdays() => Padding(
    padding: EdgeInsets.only(
      left:
          MonthGrid.horizontalPadding +
          (_settings.showWeekNumbers ? MonthGrid.weekNumberWidth : 0),
      right: MonthGrid.horizontalPadding,
    ),
    child: Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: WeekdayLabel(
              weekday: (_settings.firstWeekday - 1 + i) % 7 + 1,
            ),
          ),
      ],
    ),
  );

  Widget _buildScrollView({
    required double height,
    required double rows,
    required double bottomInset,
  }) {
    final monthHeight = rows * _rowHeight;
    _expansionTravel = height - monthHeight;

    final expansion = _expansion.value;
    final headerHeight = monthHeight + _expansionTravel * expansion;

    return NotificationListener<ScrollEndNotification>(
      onNotification: _onScrollEnd,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: CustomScrollView(
          controller: _scroll,
          physics: _MonthScrollPhysics(
            consumeDrag: _consumeDrag,
            settleExpansion: _settleExpansion,
            collapseExtent: () => _collapseExtent,
          ),
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _GridHeaderDelegate(
                minExtent: _rowHeight,
                maxExtent: headerHeight,
                builder: (context, shrinkOffset) => _buildGrid(
                  collapse: (shrinkOffset / _collapseExtent).clamp(0.0, 1.0),
                  gridHeight: headerHeight,
                  fullRowsHeight: height - bottomInset,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ConstrainedBox(
                // Izgara her zaman haftaya toplanabilsin diye liste,
                // kısa olsa bile ekranı doldurur.
                constraints: BoxConstraints(minHeight: height - _rowHeight),
                child: ListenableBuilder(
                  listenable: _view,
                  builder: (context, _) => DaySheet(
                    day: _view.focusedDay,
                    onHandleTap: _toggleExpansion,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid({
    required double collapse,
    required double gridHeight,
    required double fullRowsHeight,
  }) {
    return ListenableBuilder(
      listenable: Listenable.merge([_view, _store]),
      builder: (context, _) {
        final focused = _view.focusedDay;

        if (collapse >= 0.999) {
          return WeekPager(
            focusedDay: focused,
            rowHeight: _rowHeight,
            onDayTap: _selectDay,
            onFocus: _view.focus,
          );
        }

        // Toplanırken seçili günün haftası en üstte kalacak şekilde kayar.
        final selectedRow =
            Dates.daysBetween(
              Dates.gridStart(focused, _settings.firstWeekday),
              focused,
            ) ~/
            7;

        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: gridHeight,
            maxHeight: gridHeight,
            child: Transform.translate(
              offset: Offset(0, -selectedRow * _rowHeight * collapse),
              child: MonthPager(
                focusedDay: focused,
                rowHeight: _rowHeight,
                fullRowsHeight: fullRowsHeight,
                expansion: _expansion.value,
                onDayTap: _selectDay,
                onFocus: _view.focus,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GridHeaderDelegate extends SliverPersistentHeaderDelegate {
  @override
  final double minExtent;

  @override
  final double maxExtent;

  final Widget Function(BuildContext context, double shrinkOffset) builder;

  const _GridHeaderDelegate({
    required this.minExtent,
    required this.maxExtent,
    required this.builder,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(child: builder(context, shrinkOffset));

  @override
  bool shouldRebuild(_GridHeaderDelegate oldDelegate) => true;
}

/// Tek bir parmak hareketiyle tam ekran → ay → hafta → liste
/// sırasını izleyen kaydırma davranışı.
class _MonthScrollPhysics extends ClampingScrollPhysics {
  final double Function(double pixels, double delta) consumeDrag;
  final bool Function(double velocity) settleExpansion;
  final double Function() collapseExtent;

  const _MonthScrollPhysics({
    required this.consumeDrag,
    required this.settleExpansion,
    required this.collapseExtent,
    super.parent,
  });

  @override
  _MonthScrollPhysics applyTo(ScrollPhysics? ancestor) => _MonthScrollPhysics(
    consumeDrag: consumeDrag,
    settleExpansion: settleExpansion,
    collapseExtent: collapseExtent,
    parent: buildParent(ancestor),
  );

  /// Liste ekrana sığsa bile ızgarayı açıp toplayabilmek için.
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      super.applyPhysicsToUserOffset(
        position,
        consumeDrag(position.pixels, offset),
      );

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (settleExpansion(velocity)) return null;

    final extent = collapseExtent();
    final pixels = position.pixels;
    final simulation = super.createBallisticSimulation(position, velocity);

    // Hareket ızgaranın ortasında bitecekse ay veya hafta hâline yapışır.
    final end = pixels > 0 && pixels < extent
        ? pixels
        : simulation?.x(double.infinity) ?? pixels;
    if (end <= 0 || end >= extent) return simulation;

    final target = velocity.abs() > 200 && pixels < extent
        ? (velocity > 0 ? extent : 0.0)
        : (end > extent / 2 ? extent : 0.0);

    return ScrollSpringSimulation(
      spring,
      pixels,
      target,
      velocity,
      tolerance: toleranceFor(position),
    );
  }
}
