import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../services/api_client.dart';
import '../state/calendar_store.dart';
import '../state/reminder_store.dart';
import '../state/settings_controller.dart';
import '../state/view_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/dates.dart';
import '../utils/layout.dart';
import '../views/agenda_view.dart';
import '../views/month_view.dart';
import '../views/time_grid_view.dart';
import '../widgets/announcement_banner.dart';
import '../widgets/calendar_drawer.dart';
import '../widgets/common.dart';
import '../widgets/event_actions.dart';
import '../widgets/event_details.dart';
import '../widgets/home_app_bar.dart';
import '../widgets/home_bottom_bar.dart';
import '../widgets/home_side_rail.dart';
import '../widgets/mini_calendar.dart';
import 'events_screen.dart';
import 'year_screen.dart';

/// Ana ekran: üst çubuk, seçili takvim görünümü ve görünüm çubuğu.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final SettingsController _settings;
  late final CalendarStore _store;
  late final ReminderStore _reminders;
  late final CalendarViewController _view;

  final _scaffold = GlobalKey<ScaffoldState>();

  /// Arka plandan bu süreden sonra dönülürse veriler yenilenir.
  static const _staleAfter = Duration(minutes: 1);

  late final AppLifecycleListener _lifecycle;
  DateTime _pausedAt = DateTime.now();

  /// Açılır mini takvimin gösterdiği ay; kapalıyken null.
  DateTime? _miniMonth;
  bool _isDrawerOpen = false;

  @override
  void initState() {
    super.initState();

    final scope = AppScope.of(context);
    _settings = scope.settings;
    _store = scope.store;
    _reminders = scope.reminders;
    _view = CalendarViewController(_settings.initialView);

    _lifecycle = AppLifecycleListener(
      onPause: () => _pausedAt = DateTime.now(),
      onResume: _onResume,
    );

    _reminders.opened.addListener(_openFromNotification);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openFromNotification(),
    );
  }

  /// Bildirime dokunulduğunda etkinliğin gününe gider ve ayrıntılarını
  /// açar. Uygulama kapalıysa giriş tamamlanınca çalışır.
  Future<void> _openFromNotification() async {
    final target = _reminders.opened.value;
    if (target == null || !mounted) return;
    _reminders.opened.value = null;

    try {
      final event = await _store.findEvent(
        target.eventId,
        occurrenceDate: target.occurrenceDate,
      );
      if (!mounted) return;

      _view.jumpTo(event.start);
      await showEventDetails(context, event);
    } on SessionExpiredException {
      // Kullanıcı giriş ekranına yönlendirilir.
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    }
  }

  /// Başka bir cihazda yapılan değişiklikler görünsün ve gün
  /// değiştiyse "bugün" işareti yerine geçsin.
  void _onResume() {
    if (DateTime.now().difference(_pausedAt) < _staleAfter) return;

    setState(() {});
    _store
      ..refreshCatalog()
      ..refresh();
    AppScope.of(context).announcements.load();
  }

  @override
  void dispose() {
    _reminders.opened.removeListener(_openFromNotification);
    _lifecycle.dispose();
    _view.dispose();
    super.dispose();
  }

  void _changeView(CalendarViewType type) {
    HapticFeedback.selectionClick();
    _settings.rememberView(type);
    setState(() => _miniMonth = null);
    _view.changeType(type);
  }

  void _goToToday() {
    setState(() => _miniMonth = null);
    _view.jumpTo(DateTime.now());
  }

  void _openSearch() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const EventsScreen(autofocus: true),
    ),
  );

  /// Ay görünümünde yıl ekranını, diğerlerinde mini takvimi açar.
  Future<void> _onTitleTap() async {
    if (_view.type != CalendarViewType.month) {
      setState(() => _miniMonth = _miniMonth == null ? _view.focusedDay : null);
      return;
    }

    final month = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute(
        builder: (_) => YearScreen(initialMonth: _view.focusedDay),
      ),
    );
    if (!mounted) return;

    if (month == null || Dates.isSameMonth(month, _view.focusedDay)) {
      // Yıl ekranı tüm yılı izlemişti; yeniden yalnızca bu ay izlenir.
      _store.watch(_view.focusedDay, _view.focusedDay);
      return;
    }

    final today = DateTime.now();
    _view.jumpTo(Dates.isSameMonth(month, today) ? today : month);
  }

  /// Oluşturulan etkinliğin gününe gider; kullanıcı sonucu hemen görür.
  Future<void> _createEvent() async {
    final created = await EventActions(context).create(day: _view.focusedDay);
    if (created != null && mounted) _view.jumpTo(created.start);
  }

  bool get _canExit => !_isDrawerOpen && _miniMonth == null && !_view.canGoBack;

  /// Geri hareketi sırayla menüyü ve mini takvimi kapatır, sonra
  /// önceki görünüme döner; hiçbiri yoksa uygulamadan çıkar.
  void _onBack(bool didPop, Object? _) {
    if (didPop) return;

    if (_isDrawerOpen) {
      _scaffold.currentState?.closeDrawer();
    } else if (_miniMonth != null) {
      setState(() => _miniMonth = null);
    } else {
      _view.goBack();
    }
  }

  void _onMiniDaySelected(DateTime day) {
    setState(() => _miniMonth = null);
    _view.jumpTo(day);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(Theme.of(context).brightness),
      child: ListenableBuilder(
        listenable: _view,
        builder: (context, _) => PopScope(
          canPop: _canExit,
          onPopInvokedWithResult: _onBack,
          child: Scaffold(
            key: _scaffold,
            extendBody: true,
            // Üstte açılan formların klavyesi bu ekranı sıkıştırmasın.
            resizeToAvoidBottomInset: false,
            onDrawerChanged: (isOpen) => setState(() => _isDrawerOpen = isOpen),
            drawer: const CalendarDrawer(),
            bottomNavigationBar: context.usesSideRail
                ? null
                : HomeBottomBar(
                    selected: _view.type,
                    onSelected: _changeView,
                    onCreate: _createEvent,
                  ),
            body: SafeArea(
              bottom: false,
              child: _withSideRail(
                Column(
                  children: [
                    HomeAppBar(
                      month: _miniMonth ?? _view.focusedDay,
                      isExpanded: _miniMonth != null,
                      onTitleTap: _onTitleTap,
                      onSearch: _openSearch,
                      onToday: _goToToday,
                    ),
                    _StatusStrip(store: _store),
                    const AnnouncementBanner(),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _miniMonth == null
                          ? const SizedBox(width: double.infinity)
                          : MiniCalendar(
                              selectedDay: _view.focusedDay,
                              onDaySelected: _onMiniDaySelected,
                              onMonthChanged: (month) =>
                                  setState(() => _miniMonth = month),
                            ),
                    ),
                    Expanded(child: _buildView()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _withSideRail(Widget content) => Row(
    children: [
      if (context.usesSideRail)
        HomeSideRail(
          selected: _view.type,
          onSelected: _changeView,
          onCreate: _createEvent,
        ),
      // Telefon döndürülünce görünümün durumu korunur.
      Expanded(key: const ValueKey('content'), child: content),
    ],
  );

  Widget _buildView() {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        final type = _view.type;

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: KeyedSubtree(
            // Haftanın ilk günü değişince sayfalar yeniden hizalanır.
            key: ValueKey((type, _settings.firstWeekday)),
            child: switch (type) {
              CalendarViewType.month => MonthView(view: _view),
              CalendarViewType.agenda => AgendaView(view: _view),
              CalendarViewType.week ||
              CalendarViewType.threeDays ||
              CalendarViewType.day => TimeGridView(
                view: _view,
                dayCount: type.dayCount,
                showWeekStrip: _miniMonth == null,
              ),
            },
          ),
        );
      },
    );
  }
}

/// Yükleniyor çizgisi ve bağlantı hatası uyarısı.
class _StatusStrip extends StatelessWidget {
  final CalendarStore store;

  const _StatusStrip({required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final error = store.error;

        return Column(
          children: [
            SizedBox(
              height: 2,
              child: store.isLoading ? const LinearProgressIndicator() : null,
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: error == null
                  ? const SizedBox(width: double.infinity)
                  : _ErrorBanner(message: error, onRetry: store.load),
            ),
          ],
        );
      },
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final color = context.scheme.error;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: context.text.bodySmall?.copyWith(color: color),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: color),
            onPressed: onRetry,
            child: const Text('Tekrar dene'),
          ),
        ],
      ),
    );
  }
}
