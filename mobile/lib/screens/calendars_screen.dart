import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/user_calendar.dart';
import '../state/calendar_store.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';
import '../utils/layout.dart';
import '../widgets/calendar_form.dart';
import '../widgets/common.dart';

/// Takvim yönetimi: oluşturma, düzenleme, varsayılan yapma ve silme.
class CalendarsScreen extends StatefulWidget {
  const CalendarsScreen({super.key});

  @override
  State<CalendarsScreen> createState() => _CalendarsScreenState();
}

class _CalendarsScreenState extends State<CalendarsScreen> {
  late final CalendarStore _store = AppScope.of(context).store;

  @override
  void initState() {
    super.initState();
    // Etkinlik sayıları güncel olsun.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _store.refreshCatalog(),
    );
  }

  Future<void> _makeDefault(UserCalendar calendar) => runWithErrorMessage(
    context,
    () => _store.saveCalendar(
      id: calendar.id,
      name: calendar.name,
      description: calendar.description,
      colorHex: calendar.colorHex,
      isDefault: true,
    ),
  );

  Future<void> _delete(UserCalendar calendar) async {
    final count = calendar.eventCount;

    final confirmed = await confirm(
      context,
      title: '“${calendar.name}” silinsin mi?',
      message: count == 0
          ? 'Bu takvimde etkinlik yok. Takvim kalıcı olarak silinecek.'
          : 'Takvim ve içindeki $count etkinlik kalıcı olarak silinecek. '
                'Bu işlem geri alınamaz.',
      action: 'Sil',
    );
    if (!confirmed || !mounted) return;

    final deleted = await runWithErrorMessage(
      context,
      () => _store.deleteCalendar(calendar),
    );
    if (deleted && mounted) {
      showMessage(context, '“${calendar.name}” silindi');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Takvimler')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCalendarForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni takvim'),
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => ListView(
          padding: context.pagePadding(top: 8, bottom: 100),
          children: [
            GroupCard(
              dividerIndent: 72,
              children: [
                for (final calendar in _store.calendars)
                  _CalendarRow(
                    calendar: calendar,
                    onEdit: () => showCalendarForm(context, calendar: calendar),
                    onMakeDefault: () => _makeDefault(calendar),
                    onDelete: () => _delete(calendar),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
              child: Text(
                'Takvimleri göstermek veya gizlemek için yan menüyü kullan. '
                'Varsayılan takvim silinemez.',
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.muted,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _CalendarAction { edit, makeDefault, delete }

class _CalendarRow extends StatelessWidget {
  final UserCalendar calendar;
  final VoidCallback onEdit;
  final VoidCallback onMakeDefault;
  final VoidCallback onDelete;

  const _CalendarRow({
    required this.calendar,
    required this.onEdit,
    required this.onMakeDefault,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.toneOf(calendar.colorHex);

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
      onTap: onEdit,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: tone.container,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(Icons.calendar_today_rounded, size: 20, color: tone.accent),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              calendar.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (calendar.isDefault) ...[
            const SizedBox(width: 8),
            const _DefaultBadge(),
          ],
        ],
      ),
      subtitle: Text(
        [
          calendar.eventCount == 0
              ? 'Etkinlik yok'
              : '${calendar.eventCount} etkinlik',
          ?calendar.description,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: PopupMenuButton<_CalendarAction>(
        tooltip: 'Seçenekler',
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (action) => switch (action) {
          _CalendarAction.edit => onEdit(),
          _CalendarAction.makeDefault => onMakeDefault(),
          _CalendarAction.delete => onDelete(),
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: _CalendarAction.edit,
            child: Text('Düzenle'),
          ),
          if (!calendar.isDefault) ...[
            const PopupMenuItem(
              value: _CalendarAction.makeDefault,
              child: Text('Varsayılan yap'),
            ),
            PopupMenuItem(
              value: _CalendarAction.delete,
              child: Text('Sil', style: TextStyle(color: context.scheme.error)),
            ),
          ],
        ],
      ),
    );
  }
}

class _DefaultBadge extends StatelessWidget {
  const _DefaultBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: context.scheme.primaryContainer,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      'Varsayılan',
      style: context.text.labelSmall?.copyWith(
        color: context.scheme.onPrimaryContainer,
      ),
    ),
  );
}
