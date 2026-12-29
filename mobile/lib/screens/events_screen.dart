import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/calendar_event.dart';
import '../models/event_query.dart';
import '../state/calendar_store.dart';
import '../state/event_search_controller.dart';
import '../theme/app_colors.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';
import '../utils/dates.dart';
import '../utils/layout.dart';
import '../widgets/common.dart';
import '../widgets/event_card.dart';
import '../widgets/filter_button.dart';
import '../widgets/multi_select_sheet.dart';
import '../widgets/paged_list.dart';
import '../widgets/search_field.dart';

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
  late final CalendarStore _store;
  late final EventSearchController _search;

  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _store = AppScope.of(context).store;
    _search = EventSearchController(_store);
  }

  @override
  void dispose() {
    _search.dispose();
    _text.dispose();
    super.dispose();
  }

  void _setQuery(EventQuery query) => _search.setQuery(query);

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
    hideKeyboard();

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
    hideKeyboard();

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
    hideKeyboard();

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
        title: SearchField(
          controller: _text,
          hint: 'Etkinliklerde ara',
          autofocus: widget.autofocus,
          onChanged: _search.setText,
          onClear: _clearText,
        ),
      ),
      body: Column(
        children: [
          ListenableBuilder(
            listenable: _search,
            builder: (context, _) =>
                Column(children: [_buildFilters(), _buildPeriods()]),
          ),
          Expanded(
            child: PagedList<CalendarEvent>(
              search: _search,
              itemBuilder: _buildItem,
              emptyBuilder: (_) => _buildEmpty(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    final query = _search.query;

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: context.pagePadding().copyWith(top: 6, bottom: 6),
        children: [
          if (query.hasFilters)
            FilterButton(
              label: 'Temizle',
              icon: Icons.filter_alt_off_outlined,
              onTap: () => _setQuery(query.withoutFilters()),
            ),
          FilterButton(
            label: _describeDays(query.firstDay, query.lastDay),
            isSelected: query.firstDay != null,
            opensMenu: true,
            onTap: _pickDays,
          ),
          FilterButton(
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
          FilterButton(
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
          FilterButton(
            label: 'Hatırlatıcılı',
            isSelected: query.hasReminder,
            onTap: () =>
                _setQuery(query.copyWith(hasReminder: !query.hasReminder)),
          ),
          FilterButton(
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
    padding: context.pagePadding().copyWith(top: 4, bottom: 8),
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

  Widget _buildItem(
    BuildContext context,
    List<CalendarEvent> items,
    int index,
  ) {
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
          child: EventCard(event: event, day: event.firstDay, dimPast: false),
        ),
      ],
    );
  }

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
