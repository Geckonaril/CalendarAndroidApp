import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/event_query.dart';
import '../state/calendar_store.dart';
import '../state/event_search_controller.dart';
import '../theme/app_colors.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/event_card.dart';
import '../widgets/multi_select_sheet.dart';

/// Kullanıcının tüm etkinlikleri: arama, filtreleme ve
/// yaklaşan/geçmiş listesi.
class EventsScreen extends StatefulWidget {
  /// Arama düğmesinden açıldıysa klavye hemen gelir.
  final bool autofocus;

  const EventsScreen({super.key, this.autofocus = false});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  /// Listenin sonuna bu kadar kalınca sonraki sayfa istenir.
  static const _loadThreshold = 600.0;

  late final CalendarStore _store;
  late final EventSearchController _search;

  final _text = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _store = AppScope.of(context).store;
    _search = EventSearchController(_store);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < _loadThreshold) _search.loadMore();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _setQuery(EventQuery query) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _search.setQuery(query);
  }

  void _clearText() {
    _text.clear();
    _setQuery(_search.query.copyWith(text: ''));
  }

  void _clearAll() {
    _text.clear();
    _setQuery(EventQuery(period: _search.query.period));
  }

  // ---------------------------------------------------------------
  // Filtreler

  Future<void> _pickDays() async {
    FocusScope.of(context).unfocus();

    final today = Dates.today();
    final monthStart = DateTime(today.year, today.month);
    final weekStart = Dates.startOfWeek(
      today,
      AppScope.of(context).settings.firstWeekday,
    );

    final options = <(String, (DateTime, DateTime)?)>[
      ('Tüm tarihler', null),
      ('Bugün', (today, today)),
      ('Bu hafta', (weekStart, Dates.addDays(weekStart, 6))),
      ('Bu ay', (monthStart, DateTime(today.year, today.month + 1, 0))),
    ];

    final index = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) =>
          _DayRangeSheet(labels: [for (final (label, _) in options) label]),
    );
    if (index == null || !mounted) return;

    if (index < options.length) {
      _setQuery(_search.query.copyWith(days: () => options[index].$2));
      return;
    }

    final query = _search.query;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: query.firstDay == null
          ? null
          : DateTimeRange(start: query.firstDay!, end: query.lastDay!),
      helpText: 'Tarih aralığı',
      saveText: 'Uygula',
    );
    if (picked != null) {
      _setQuery(query.copyWith(days: () => (picked.start, picked.end)));
    }
  }

  Future<void> _pickCalendars() async {
    FocusScope.of(context).unfocus();

    final selected = await showMultiSelect(
      context,
      title: 'Takvimler',
      selected: _search.query.calendarIds,
      options: [
        for (final calendar in _store.calendars)
          (
            id: calendar.id,
            label: calendar.name,
            leading: ColorDot(calendar.colorHex, size: 16),
          ),
      ],
    );
    if (selected != null) {
      _setQuery(_search.query.copyWith(calendarIds: selected));
    }
  }

  Future<void> _pickCategories() async {
    FocusScope.of(context).unfocus();

    final selected = await showMultiSelect(
      context,
      title: 'Kategoriler',
      selected: _search.query.categoryIds,
      options: [
        for (final category in _store.categories)
          (
            id: category.id,
            label: category.name,
            leading: Icon(
              categoryIcon(category.iconKey),
              size: 20,
              color: context.toneOf(category.colorHex).accent,
            ),
          ),
      ],
    );
    if (selected != null) {
      _setQuery(_search.query.copyWith(categoryIds: selected));
    }
  }

  /// Tek seçimde adı, çoklu seçimde sayısı yazılır.
  static String _summary(String label, Set<int> ids, String? Function() name) =>
      switch (ids.length) {
        0 => label,
        1 => name() ?? label,
        final count => '$label · $count',
      };

  static String _describeDays(DateTime? first, DateTime? last) {
    if (first == null || last == null) return 'Tarih';
    if (first == last) {
      return Dates.relativeDay(first) ?? Dates.medium(first);
    }
    return first.year == last.year
        ? '${Dates.dayMonth(first)} – ${Dates.dayMonth(last)}'
        : '${Dates.medium(first)} – ${Dates.medium(last)}';
  }

  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: ListenableBuilder(
            listenable: _text,
            builder: (context, _) => TextField(
              controller: _text,
              autofocus: widget.autofocus,
              textInputAction: TextInputAction.search,
              onChanged: _search.setText,
              onSubmitted: (_) => _search.search(),
              decoration: InputDecoration(
                hintText: 'Etkinliklerde ara',
                fillColor: context.colors.sheet,
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded, size: 22),
                suffixIcon: _text.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Aramayı temizle',
                        onPressed: _clearText,
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
              ),
            ),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: _search,
        builder: (context, _) => Column(
          children: [
            _buildFilters(),
            _buildPeriods(),
            SizedBox(
              height: 2,
              child: _search.isLoading ? const LinearProgressIndicator() : null,
            ),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final query = _search.query;

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          if (query.hasFilters)
            _FilterButton(
              label: 'Temizle',
              icon: Icons.filter_alt_off_outlined,
              onTap: () => _setQuery(query.withoutFilters()),
            ),
          _FilterButton(
            label: _describeDays(query.firstDay, query.lastDay),
            isSelected: query.firstDay != null,
            opensMenu: true,
            onTap: _pickDays,
          ),
          _FilterButton(
            label: _summary(
              'Takvim',
              query.calendarIds,
              () => _store.calendars
                  .where((c) => c.id == query.calendarIds.first)
                  .firstOrNull
                  ?.name,
            ),
            isSelected: query.calendarIds.isNotEmpty,
            opensMenu: true,
            onTap: _pickCalendars,
          ),
          _FilterButton(
            label: _summary(
              'Kategori',
              query.categoryIds,
              () => _store.categories
                  .where((c) => c.id == query.categoryIds.first)
                  .firstOrNull
                  ?.name,
            ),
            isSelected: query.categoryIds.isNotEmpty,
            opensMenu: true,
            onTap: _pickCategories,
          ),
          _FilterButton(
            label: 'Hatırlatıcılı',
            isSelected: query.hasReminder,
            onTap: () =>
                _setQuery(query.copyWith(hasReminder: !query.hasReminder)),
          ),
          _FilterButton(
            label: 'Tekrarlayan',
            isSelected: query.isRecurring,
            onTap: () =>
                _setQuery(query.copyWith(isRecurring: !query.isRecurring)),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriods() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: SizedBox(
      width: double.infinity,
      child: SegmentedButton<EventPeriod>(
        showSelectedIcon: false,
        segments: [
          for (final period in EventPeriod.values)
            ButtonSegment(
              value: period,
              label: Text(switch (_search.countOf(period)) {
                final count? => '${period.label} ($count)',
                null => period.label,
              }),
            ),
        ],
        selected: {_search.query.period},
        onSelectionChanged: (selection) =>
            _setQuery(_search.query.copyWith(period: selection.first)),
      ),
    ),
  );

  Widget _buildResults() {
    final items = _search.items;

    if (_search.error case final error? when items.isEmpty) {
      return _Centered(
        child: EmptyState(
          icon: Icons.cloud_off_rounded,
          title: error,
          action: TextButton(
            onPressed: _search.search,
            child: const Text('Tekrar dene'),
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return _search.isReady && !_search.isLoading
          ? _Centered(child: _buildEmpty())
          : const SizedBox.shrink();
    }

    return ListView.builder(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      itemCount: items.length + (_search.hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == items.length) return _buildMoreRow();

        final event = items[index];
        final isFirstOfDay =
            index == 0 || items[index - 1].firstDay != event.firstDay;

        return Column(
          key: ValueKey(event.key),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isFirstOfDay) _DayHeader(day: event.firstDay),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: EventCard(
                event: event,
                day: event.firstDay,
                dimPast: false,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Sonraki sayfa yüklenirken gösterge, yüklenemezse yeniden deneme.
  Widget _buildMoreRow() => Padding(
    padding: const EdgeInsets.all(12),
    child: Center(
      child: _search.error == null
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            )
          : TextButton(
              onPressed: _search.loadMore,
              child: const Text('Devamını yükle'),
            ),
    ),
  );

  /// Sonuç yoksa diğer dönemi veya ölçütleri kaldırmayı önerir.
  Widget _buildEmpty() {
    final query = _search.query;

    final other = query.period == EventPeriod.upcoming
        ? EventPeriod.past
        : EventPeriod.upcoming;
    final otherCount = _search.countOf(other) ?? 0;

    if (query.isEmpty && otherCount == 0) {
      return const EmptyState(
        icon: Icons.event_note_rounded,
        title: 'Henüz etkinliğin yok',
        message: 'Takvimdeki + düğmesiyle ilk etkinliğini ekleyebilirsin.',
      );
    }

    return EmptyState(
      icon: query.isEmpty
          ? Icons.event_available_rounded
          : Icons.search_off_rounded,
      title: query.isEmpty
          ? query.period == EventPeriod.upcoming
                ? 'Yaklaşan etkinliğin yok'
                : 'Geçmiş etkinliğin yok'
          : 'Eşleşen etkinlik bulunamadı',
      action: otherCount > 0
          ? TextButton(
              onPressed: () => _setQuery(query.copyWith(period: other)),
              child: Text(
                other == EventPeriod.past
                    ? 'Geçmişteki $otherCount etkinliği göster'
                    : 'Yaklaşan $otherCount etkinliği göster',
              ),
            )
          : TextButton(
              onPressed: _clearAll,
              child: const Text('Aramayı ve filtreleri temizle'),
            ),
    );
  }
}

class _Centered extends StatelessWidget {
  final Widget child;

  const _Centered({required this.child});

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: child,
    ),
  );
}

/// "Yarın · 30 Aralık Çarşamba"; bu yıl değilse yılıyla.
class _DayHeader extends StatelessWidget {
  final DateTime day;

  const _DayHeader({required this.day});

  @override
  Widget build(BuildContext context) {
    final relative = Dates.relativeDay(day);
    final date = day.year == DateTime.now().year
        ? Dates.dayMonthWeekday(day)
        : Dates.full(day);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Text(
        [?relative, date].join(' · '),
        style: context.text.labelLarge?.copyWith(
          color: Dates.isToday(day)
              ? context.scheme.primary
              : context.colors.muted,
        ),
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool isSelected;

  /// Dokununca seçenekler mi açılır?
  final bool opensMenu;
  final VoidCallback onTap;

  const _FilterButton({
    required this.label,
    this.icon,
    this.isSelected = false,
    this.opensMenu = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? context.scheme.onPrimary
        : context.scheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: isSelected ? context.scheme.primary : context.colors.sheet,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 0, opensMenu ? 8 : 14, 0),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: context.text.labelLarge?.copyWith(
                      fontSize: 13.5,
                      color: color,
                    ),
                  ),
                  if (opensMenu)
                    Icon(Icons.arrow_drop_down_rounded, color: color),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hazır tarih aralıkları; son satır özel aralık içindir.
class _DayRangeSheet extends StatelessWidget {
  final List<String> labels;

  const _DayRangeSheet({required this.labels});

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
            child: Text('Tarih', style: context.text.titleLarge),
          ),
          for (final (index, label) in [
            ...labels,
            'Tarih aralığı seç…',
          ].indexed)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(label),
              onTap: () => Navigator.pop(context, index),
            ),
        ],
      ),
    ),
  );
}
