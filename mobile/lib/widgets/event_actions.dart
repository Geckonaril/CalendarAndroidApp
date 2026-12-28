import 'dart:async';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/calendar_event.dart';
import '../screens/event_editor_screen.dart';
import '../services/api_client.dart';
import '../state/calendar_store.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';

/// Bir etkinlik üzerinde yapılabilecek işlemler: oluşturma, düzenleme,
/// çoğaltma, taşıma ve silme. Tüm görünümler aynı akışı kullanır.
class EventActions {
  static const _undoDuration = Duration(seconds: 5);

  final NavigatorState _navigator;
  final ScaffoldMessengerState _messenger;
  final CalendarStore _store;

  EventActions(BuildContext context)
    : _navigator = Navigator.of(context),
      _messenger = ScaffoldMessenger.of(context),
      _store = AppScope.of(context).store;

  /// Yeni etkinlik formunu açar. [start] verilmezse uygun bir saat seçilir.
  /// Kaydedilirse etkinliği, vazgeçilirse null döndürür.
  Future<CalendarEvent?> create({DateTime? day, DateTime? start}) =>
      _openEditor(EventEditorScreen(initialDay: day, initialStart: start));

  Future<CalendarEvent?> edit(CalendarEvent event) =>
      _openEditor(EventEditorScreen(event: event));

  /// Etkinliğin kopyasıyla dolu yeni bir form açar.
  Future<CalendarEvent?> duplicate(CalendarEvent event) =>
      _openEditor(EventEditorScreen(event: event, isCopy: true));

  Future<CalendarEvent?> _openEditor(EventEditorScreen screen) =>
      _navigator.push<CalendarEvent>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => screen),
      );

  /// Sürüklenerek yeni saatine bırakılan etkinliği kaydeder.
  Future<void> move(CalendarEvent event, CalendarEvent moved) async {
    var scope = EventScope.all;

    if (event.isRecurring) {
      final selected = await askEventScope(
        _navigator.context,
        title: 'Tekrarlayan etkinliği taşı',
      );
      if (selected == null) return;
      scope = selected;
    }

    try {
      final saved = await _store.moveEvent(event, moved, scope: scope);
      final when = moved.isAllDay
          ? Dates.dayMonthWeekday(moved.start)
          : '${Dates.dayMonthWeekday(moved.start)}, ${Dates.time(moved.start)}';

      _showUndo(
        'Taşındı: $when',
        // Birden çok tekrar kaydırıldığında tek adımda geri alınamaz.
        onUndo: event.isRecurring && scope != EventScope.single
            ? null
            : () =>
                  _store.moveEvent(saved, saved.moveTo(event.start, event.end)),
      );
    } on ApiException catch (error) {
      _showError(error);
    }
  }

  /// Etkinliği ekrandan kaldırır ve kısa bir süre geri alma imkânı verir.
  Future<void> delete(CalendarEvent event) async {
    var scope = EventScope.all;

    if (event.isRecurring) {
      final selected = await askEventScope(
        _navigator.context,
        title: 'Tekrarlayan etkinliği sil',
        isDestructive: true,
      );
      if (selected == null) return;
      scope = selected;
    }

    // Önceki silmenin bildirimi kapanacağı için o silme kesinleştirilir.
    unawaited(_store.flushPendingDeletes());
    final pending = _store.hideEvent(event, scope);

    _messenger.clearSnackBars();
    final reason = await _messenger
        .showSnackBar(
          SnackBar(
            content: Text(
              scope == EventScope.single || !event.isRecurring
                  ? 'Etkinlik silindi'
                  : 'Etkinlikler silindi',
            ),
            duration: _undoDuration,
            persist: false,
            action: SnackBarAction(label: 'Geri al', onPressed: () {}),
          ),
        )
        .closed;

    if (reason == SnackBarClosedReason.action) {
      _store.restoreEvent(pending);
      return;
    }

    try {
      await _store.commitDelete(pending);
    } on ApiException catch (error) {
      _showError(error);
    }
  }

  void _showUndo(String message, {Future<void> Function()? onUndo}) {
    _messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: _undoDuration,
          persist: false,
          action: onUndo == null
              ? null
              : SnackBarAction(
                  label: 'Geri al',
                  onPressed: () async {
                    try {
                      await onUndo();
                    } on ApiException catch (error) {
                      _showError(error);
                    }
                  },
                ),
        ),
      );
  }

  void _showError(ApiException error) {
    if (error is SessionExpiredException) return;

    _messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(error.message)));
  }
}

/// Tekrarlayan etkinlikte değişikliğin kapsamını sorar.
/// Vazgeçilirse null döner.
Future<EventScope?> askEventScope(
  BuildContext context, {
  required String title,
  bool isDestructive = false,
  bool allowSingle = true,
}) {
  final options = [
    if (allowSingle)
      (EventScope.single, 'Yalnızca bu etkinlik', Icons.event_rounded),
    (
      EventScope.following,
      'Bu ve sonraki etkinlikler',
      Icons.event_repeat_rounded,
    ),
    (EventScope.all, 'Serideki tüm etkinlikler', Icons.calendar_month_rounded),
  ];

  return showModalBottomSheet<EventScope>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
              child: Text(title, style: context.text.titleLarge),
            ),
            Material(
              color: context.colors.raised,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (scope, label, icon) in options)
                    ListTile(
                      leading: Icon(
                        icon,
                        color: isDestructive
                            ? context.scheme.error
                            : context.scheme.primary,
                      ),
                      title: Text(label),
                      onTap: () => Navigator.pop(context, scope),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
