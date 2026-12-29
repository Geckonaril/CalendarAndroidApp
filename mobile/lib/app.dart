import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;

import 'app_scope.dart';
import 'models/app_user.dart';
import 'notifications/local_notifications.dart';
import 'notifications/reminder_notification.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'services/admin_service.dart';
import 'services/announcement_service.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/calendar_service.dart';
import 'services/category_service.dart';
import 'services/event_service.dart';
import 'services/reminder_service.dart';
import 'services/session_store.dart';
import 'state/announcement_store.dart';
import 'state/calendar_store.dart';
import 'state/reminder_store.dart';
import 'state/settings_controller.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/app_logo.dart';

/// Uygulamanın kökü: servisleri kurar, oturumu izler, temayı uygular.
class TakvimApp extends StatefulWidget {
  final SettingsController settings;

  /// Testlerde sahte API, oturum ve bildirim verebilmek için.
  final http.Client? httpClient;
  final SessionStore? session;
  final NotificationGateway? notifications;

  const TakvimApp({
    super.key,
    required this.settings,
    this.httpClient,
    this.session,
    this.notifications,
  });

  @override
  State<TakvimApp> createState() => _TakvimAppState();
}

enum _SessionStatus { checking, unreachable, signedOut, signedIn }

class _TakvimAppState extends State<TakvimApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  late final AuthService _auth;
  late final CalendarStore _store;
  late final ReminderStore _reminders;
  late final AnnouncementStore _announcements;
  late final AdminService _admin;
  late final AppLifecycleListener _lifecycle;

  int _syncedEventsVersion = 0;

  _SessionStatus _status = _SessionStatus.checking;

  /// Açılışta API'ye ulaşılamadıysa aralıklarla yeniden dener.
  static const _reconnectInterval = Duration(seconds: 8);
  Timer? _reconnect;

  AppUser? _user;

  @override
  void initState() {
    super.initState();

    final session = widget.session ?? SessionStore();
    final api = ApiClient(session: session, client: widget.httpClient)
      ..onSessionExpired = _handleSessionExpired
      ..onForbidden = _refreshUser;

    _auth = AuthService(api: api, session: session);
    _store = CalendarStore(
      events: EventService(api),
      calendars: CalendarService(api),
      categories: CategoryService(api),
      reminders: ReminderService(api),
    );

    final notifications = widget.notifications ?? LocalNotifications();
    unawaited(_initializeNotifications(notifications));

    _reminders = ReminderStore(
      service: ReminderService(api),
      notifications: notifications,
      settings: widget.settings,
    );

    _announcements = AnnouncementStore(
      service: AnnouncementService(api),
      settings: widget.settings,
    );
    _admin = AdminService(api);

    _store.addListener(_syncReminders);
    _lifecycle = AppLifecycleListener(onResume: _onResume);

    _applySettings();
    widget.settings.addListener(_applySettings);

    _restoreSession();
  }

  @override
  void dispose() {
    _reconnect?.cancel();
    _lifecycle.dispose();
    _store
      ..removeListener(_syncReminders)
      ..dispose();
    widget.settings.removeListener(_applySettings);
    super.dispose();
  }

  void _applySettings() => _store.showHolidays = widget.settings.showHolidays;

  /// Uygulamadan uzaktayken bildirim izni veya kullanıcının
  /// yetkisi değişmiş olabilir.
  void _onResume() {
    _reminders.refreshPermission();
    _refreshUser();
  }

  Future<void> _initializeNotifications(NotificationGateway gateway) async {
    try {
      await gateway.initialize();
    } on Exception catch (error) {
      debugPrint('Bildirimler başlatılamadı: $error');
    }
  }

  /// Etkinlikler değiştikçe telefondaki bildirimler yenilenir.
  void _syncReminders() {
    if (_store.eventsVersion == _syncedEventsVersion) return;
    _syncedEventsVersion = _store.eventsVersion;
    _reminders.sync();
  }

  // ---------------------------------------------------------------
  // Oturum

  /// [isAutomatic] denemelerde "ulaşılamıyor" ekranı yerinde kalır.
  Future<void> _restoreSession({bool isAutomatic = false}) async {
    _reconnect?.cancel();
    if (!isAutomatic) setState(() => _status = _SessionStatus.checking);

    try {
      final user = await _auth.restoreSession();
      if (!mounted) return;
      user == null ? _showSignedOut() : _handleSignedIn(user);
    } on ApiException {
      if (!mounted) return;
      setState(() => _status = _SessionStatus.unreachable);
      _reconnect = Timer(
        _reconnectInterval,
        () => _restoreSession(isAutomatic: true),
      );
    }
  }

  void _handleSignedIn(AppUser user) {
    setState(() {
      _user = user;
      _status = _SessionStatus.signedIn;
    });
    _store.load();
    _reminders.start(user.id);
    _announcements.load();
  }

  /// Kullanıcının adını ve rolünü günceller. Yöneticilik yetkisi
  /// alındıysa açık yönetim ekranları kapatılır.
  Future<void> _refreshUser() async {
    if (_status != _SessionStatus.signedIn) return;

    try {
      final user = await _auth.restoreSession();
      if (!mounted || user == null || _status != _SessionStatus.signedIn) {
        return;
      }

      final hasLostAccess = _user!.isAdmin && !user.isAdmin;
      setState(() => _user = user);

      if (hasLostAccess) {
        _navigator.currentState?.popUntil((route) => route.isFirst);
        _showMessage('Yönetici yetkin kaldırıldı.');
      }
    } on ApiException {
      // Bağlantı yoksa eldeki bilgilerle devam edilir.
    }
  }

  void _showSignedOut() => setState(() {
    _user = null;
    _status = _SessionStatus.signedOut;
  });

  /// Silinen hesapta bekleyen işlem gönderilmez.
  Future<void> _logout({bool isAccountDeleted = false}) async {
    if (!isAccountDeleted) await _store.flushPendingDeletes();
    await _reminders.stop();
    await _endSession();
    if (isAccountDeleted) _showMessage('Hesabın silindi.');
  }

  /// Token'ın süresi doldu, hesap silindi veya askıya alındı.
  Future<void> _handleSessionExpired(String message) async {
    if (_status != _SessionStatus.signedIn) return;

    // Aynı anda biten birden çok istek tek uyarı gösterir.
    _status = _SessionStatus.signedOut;
    await _endSession();

    _showMessage(message);
  }

  void _showMessage(String message) => _messenger.currentState
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _endSession() async {
    await _auth.logout();
    if (!mounted) return;

    _navigator.currentState?.popUntil((route) => route.isFirst);
    _showSignedOut();
    _store.reset();
    _announcements.clear();
  }

  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => MaterialApp(
        title: 'Takvim+',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigator,
        scaffoldMessengerKey: _messenger,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: widget.settings.themeMode,
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Takvim ızgarası çok büyük yazılarda taşmasın diye
        // sistem yazı boyutu makul bir üst sınırla uygulanır.
        builder: (context, child) => AppScope(
          settings: widget.settings,
          store: _store,
          reminders: _reminders,
          announcements: _announcements,
          admin: _admin,
          auth: _auth,
          user: _user,
          onUserChanged: (user) => setState(() => _user = user),
          logout: _logout,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: child!,
          ),
        ),
        home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: switch (_status) {
            _SessionStatus.checking => const _SplashScreen(),
            _SessionStatus.unreachable => _UnreachableScreen(
              onRetry: _restoreSession,
            ),
            _SessionStatus.signedOut => AuthScreen(
              auth: _auth,
              onAuthenticated: _handleSignedIn,
            ),
            _SessionStatus.signedIn => const HomeScreen(),
          },
        ),
      ),
    );
  }
}

/// Oturum denetlenirken gösterilir; Android açılış ekranıyla aynıdır.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: AppLogo(size: 96)));
}

/// Açılışta API'ye ulaşılamadığında gösterilir. Oturum silinmez.
class _UnreachableScreen extends StatelessWidget {
  final VoidCallback onRetry;

  const _UnreachableScreen({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: context.colors.selection,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_off_rounded,
                    size: 40,
                    color: context.scheme.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Sunucuya ulaşılamıyor',
                  style: context.text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  "API'nin çalıştığından ve telefonun bağlı olduğundan "
                  'emin olup tekrar dene.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.muted,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tekrar dene'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
