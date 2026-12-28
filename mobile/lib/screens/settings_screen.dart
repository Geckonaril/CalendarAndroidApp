import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/event_reminder.dart';
import '../state/settings_controller.dart';
import '../state/view_controller.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/notification_banner.dart';

/// Görünüm ve etkinlik tercihleri. Değişiklikler anında uygulanır.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const _themeLabels = {
    ThemeMode.system: 'Sistem',
    ThemeMode.light: 'Açık',
    ThemeMode.dark: 'Koyu',
  };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settings;
    final reminders = scope.reminders;

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            const SectionLabel(
              'Görünüm',
              padding: EdgeInsets.fromLTRB(8, 12, 8, 8),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Tema', style: context.text.bodyLarge),
                    const SizedBox(height: 12),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: [
                        for (final MapEntry(:key, :value)
                            in _themeLabels.entries)
                          ButtonSegment(value: key, label: Text(value)),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (selection) =>
                          settings.themeMode = selection.first,
                    ),
                  ],
                ),
              ),
            ),
            const SectionLabel(
              'Takvim',
              padding: EdgeInsets.fromLTRB(8, 24, 8, 8),
            ),
            GroupCard(
              dividerIndent: 16,
              children: [
                _ChoiceTile<CalendarViewType?>(
                  title: 'Açılış görünümü',
                  value: settings.defaultView,
                  options: const [null, ...CalendarViewType.values],
                  labelOf: (view) => view?.label ?? 'Son kullanılan',
                  onChanged: (view) => settings.defaultView = view,
                ),
                _ChoiceTile<int>(
                  title: 'Haftanın ilk günü',
                  value: settings.firstWeekday,
                  options: const [
                    DateTime.monday,
                    DateTime.saturday,
                    DateTime.sunday,
                  ],
                  labelOf: (day) => Dates.weekdayNames[day - 1],
                  onChanged: (day) => settings.firstWeekday = day,
                ),
                SwitchListTile(
                  title: const Text('Hafta numaraları'),
                  value: settings.showWeekNumbers,
                  onChanged: (value) => settings.showWeekNumbers = value,
                ),
                SwitchListTile(
                  title: const Text('Resmî tatiller'),
                  subtitle: Text(
                    "Türkiye'deki ulusal ve dini bayramlar",
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                  value: settings.showHolidays,
                  onChanged: (value) => settings.showHolidays = value,
                ),
              ],
            ),
            const SectionLabel(
              'Etkinlikler',
              padding: EdgeInsets.fromLTRB(8, 24, 8, 8),
            ),
            GroupCard(
              children: [
                _ChoiceTile<int>(
                  title: 'Varsayılan süre',
                  value: settings.defaultDuration,
                  options: SettingsController.durations,
                  labelOf: (minutes) =>
                      Dates.duration(Duration(minutes: minutes)),
                  onChanged: (minutes) => settings.defaultDuration = minutes,
                ),
              ],
            ),
            const SectionLabel(
              'Bildirimler',
              padding: EdgeInsets.fromLTRB(8, 24, 8, 8),
            ),
            if (settings.notificationsEnabled)
              const NotificationBanner(margin: EdgeInsets.only(bottom: 8)),
            GroupCard(
              dividerIndent: 16,
              children: [
                SwitchListTile(
                  title: const Text('Etkinlik bildirimleri'),
                  subtitle: Text(
                    'Bu telefonda hatırlatıcıları göster',
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                  value: settings.notificationsEnabled,
                  onChanged: reminders.setNotificationsEnabled,
                ),
                for (final isAllDay in const [false, true])
                  _ChoiceTile<int?>(
                    title: isAllDay
                        ? 'Tüm gün hatırlatıcısı'
                        : 'Varsayılan hatırlatıcı',
                    value: settings.defaultReminder(isAllDay: isAllDay),
                    options: [
                      null,
                      ...ReminderTimes.presets(isAllDay: isAllDay),
                    ],
                    labelOf: (minutes) => minutes == null
                        ? 'Yok'
                        : ReminderTimes.label(minutes, isAllDay: isAllDay),
                    onChanged: (minutes) => settings.setDefaultReminder(
                      minutes,
                      isAllDay: isAllDay,
                    ),
                  ),
                ListTile(
                  title: const Text('Deneme bildirimi gönder'),
                  enabled: settings.notificationsEnabled,
                  onTap: () => _sendSample(context),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
              child: Text(
                'Bildirimler gelmiyorsa telefonun ayarlarında Takvim+ için '
                'otomatik başlatmayı aç ve pil kısıtlamasını kaldır '
                '(Xiaomi, Huawei ve benzeri telefonlarda gerekir).',
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.muted,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// İzin yoksa önce ister; bildirimin görünümü hemen denenebilir.
Future<void> _sendSample(BuildContext context) async {
  final reminders = AppScope.of(context).reminders;

  if (!reminders.isAllowed) await reminders.unblock();
  if (reminders.isAllowed) await reminders.showSample();
}

/// Seçili değeri gösteren, dokununca seçenekleri açan satır.
class _ChoiceTile<T> extends StatelessWidget {
  final String title;
  final T value;
  final List<T> options;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  const _ChoiceTile({
    required this.title,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
  });

  Future<void> _choose(BuildContext context) async {
    final index = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                child: Text(title, style: context.text.titleLarge),
              ),
              for (final (index, option) in options.indexed)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(
                    labelOf(option),
                    style: context.text.bodyLarge?.copyWith(
                      color: option == value ? context.scheme.primary : null,
                      fontWeight: option == value ? FontWeight.w600 : null,
                    ),
                  ),
                  trailing: option == value
                      ? Icon(Icons.check_rounded, color: context.scheme.primary)
                      : null,
                  onTap: () => Navigator.pop(context, index),
                ),
            ],
          ),
        ),
      ),
    );

    if (index != null) onChanged(options[index]);
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          labelOf(value),
          style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
        ),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right_rounded, color: context.colors.faint),
      ],
    ),
    onTap: () => _choose(context),
  );
}
