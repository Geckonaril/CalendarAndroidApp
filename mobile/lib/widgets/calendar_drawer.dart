import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../data/turkish_holidays.dart';
import '../models/user_calendar.dart';
import '../screens/account_screen.dart';
import '../screens/admin/admin_screen.dart';
import '../screens/calendars_screen.dart';
import '../screens/categories_screen.dart';
import '../screens/events_screen.dart';
import '../screens/reminders_screen.dart';
import '../screens/settings_screen.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';
import 'calendar_form.dart';
import 'common.dart';
import 'user_avatar.dart';

/// Yan menü: takvimleri gösterip gizleme, yönetim ekranları ve hesap.
class CalendarDrawer extends StatelessWidget {
  const CalendarDrawer({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.pop(context);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final store = scope.store;
    final settings = scope.settings;

    return Drawer(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([store, settings]),
          builder: (context, _) {
            final calendars = store.calendars;
            final hasHidden = calendars.any((c) => !c.isVisible);

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    children: [
                      _AccountHeader(
                        onTap: () => _open(context, const AccountScreen()),
                      ),
                      SectionLabel(
                        'Takvimlerim',
                        padding: const EdgeInsets.fromLTRB(12, 18, 4, 4),
                        trailing: hasHidden
                            ? TextButton(
                                onPressed: () => runWithErrorMessage(
                                  context,
                                  store.showAllCalendars,
                                ),
                                child: const Text('Tümünü göster'),
                              )
                            : const SizedBox(height: 44),
                      ),
                      Card(
                        child: Column(
                          children: [
                            for (final calendar in calendars)
                              _CalendarTile(
                                calendar: calendar,
                                canIsolate: calendars.length > 1,
                              ),
                            _ToggleTile(
                              name: TurkishHolidays.calendarName,
                              colorHex: TurkishHolidays.colorHex,
                              isVisible: settings.showHolidays,
                              onChanged: () => settings.showHolidays =
                                  !settings.showHolidays,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      _MenuItem(
                        icon: Icons.add_rounded,
                        label: 'Yeni takvim',
                        onTap: () => showCalendarForm(context),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Divider(),
                      ),
                      _MenuItem(
                        icon: Icons.event_note_outlined,
                        label: 'Etkinliklerim',
                        onTap: () => _open(context, const EventsScreen()),
                      ),
                      _MenuItem(
                        icon: Icons.notifications_none_rounded,
                        label: 'Hatırlatıcılar',
                        onTap: () => _open(context, const RemindersScreen()),
                      ),
                      _MenuItem(
                        icon: Icons.edit_calendar_outlined,
                        label: 'Takvimleri yönet',
                        onTap: () => _open(context, const CalendarsScreen()),
                      ),
                      _MenuItem(
                        icon: Icons.sell_outlined,
                        label: 'Kategoriler',
                        onTap: () => _open(context, const CategoriesScreen()),
                      ),
                      _MenuItem(
                        icon: Icons.settings_outlined,
                        label: 'Ayarlar',
                        onTap: () => _open(context, const SettingsScreen()),
                      ),
                      if (scope.user?.isAdmin ?? false)
                        _MenuItem(
                          icon: Icons.admin_panel_settings_outlined,
                          label: 'Yönetim',
                          onTap: () => _open(context, const AdminScreen()),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: _MenuItem(
                    icon: Icons.logout_rounded,
                    label: 'Çıkış yap',
                    onTap: () => AccountScreen.confirmLogout(context),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Kullanıcı bilgileri; dokununca hesap ekranı açılır.
class _AccountHeader extends StatelessWidget {
  final VoidCallback onTap;

  const _AccountHeader({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();

    return Semantics(
      button: true,
      hint: 'Hesabım',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              UserAvatar(user),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (user.isAdmin) ...[
                const SizedBox(width: 8),
                const StatusBadge('Yönetici'),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarTile extends StatelessWidget {
  final UserCalendar calendar;
  final bool canIsolate;

  const _CalendarTile({required this.calendar, required this.canIsolate});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;

    return _ToggleTile(
      name: calendar.name,
      colorHex: calendar.colorHex,
      isVisible: calendar.isVisible,
      onChanged: () =>
          runWithErrorMessage(context, () => store.toggleCalendar(calendar)),
      // Basılı tutunca yalnızca bu takvim gösterilir.
      onIsolate: canIsolate
          ? () {
              HapticFeedback.mediumImpact();
              runWithErrorMessage(
                context,
                () => store.showOnlyCalendar(calendar),
              );
            }
          : null,
    );
  }
}

/// Takvimin renginde onay kutusu olan satır.
class _ToggleTile extends StatelessWidget {
  final String name;
  final String colorHex;
  final bool isVisible;
  final VoidCallback onChanged;
  final VoidCallback? onIsolate;

  const _ToggleTile({
    required this.name,
    required this.colorHex,
    required this.isVisible,
    required this.onChanged,
    this.onIsolate,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.toneOf(colorHex);

    return MergeSemantics(
      child: Semantics(
        checked: isVisible,
        onLongPressHint: onIsolate == null ? null : 'yalnızca bunu göster',
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged();
          },
          onLongPress: onIsolate,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 4, 0),
            child: SizedBox(
              height: 50,
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: isVisible ? tone.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: tone.accent, width: 2),
                    ),
                    child: isVisible
                        ? Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: tone.onAccent,
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyLarge?.copyWith(
                        fontSize: 15,
                        color: isVisible ? null : context.colors.muted,
                      ),
                    ),
                  ),
                  if (onIsolate != null)
                    IconButton(
                      tooltip: 'Yalnızca bunu göster',
                      onPressed: onIsolate,
                      icon: const Icon(Icons.filter_center_focus_rounded),
                      iconSize: 19,
                      color: context.colors.faint,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, size: 22),
    title: Text(label, style: context.text.bodyLarge?.copyWith(fontSize: 15)),
    minTileHeight: 50,
    horizontalTitleGap: 14,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    onTap: onTap,
  );
}
