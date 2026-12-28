import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../theme/app_theme.dart';
import 'reminder_notification.dart';

const _snoozeAction = 'snooze';
const _snoozeDuration = Duration(minutes: 10);

/// Bildirimlerin görünümü. Kanal, Android ayarlarında kullanıcının
/// sesini ve önemini değiştirebildiği başlıktır.
const _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'event_reminders',
    'Etkinlik hatırlatıcıları',
    channelDescription: 'Etkinliklerin başlamasından önce gelen bildirimler',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
    color: AppTheme.brand,
    actions: [AndroidNotificationAction(_snoozeAction, '10 dk ertele')],
  ),
);

/// Deneme bildirimi bir etkinliğe ait olmadığı için ertelenemez.
const _sampleDetails = NotificationDetails(
  android: AndroidNotificationDetails(
    'event_reminders',
    'Etkinlik hatırlatıcıları',
    channelDescription: 'Etkinliklerin başlamasından önce gelen bildirimler',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
    color: AppTheme.brand,
  ),
);

/// "Ertele" düğmesi. Uygulama kapalıyken de çalışabilmesi için ayrı
/// bir isolate içinde, uygulamanın geri kalanı yüklenmeden çağrılır.
@pragma('vm:entry-point')
Future<void> onNotificationAction(NotificationResponse response) async {
  if (response.actionId != _snoozeAction) return;

  final notification = ReminderNotification.decode(
    response.id,
    response.payload,
  );
  if (notification == null) return;

  AndroidFlutterLocalNotificationsPlugin.registerWith();
  await _schedule(
    FlutterLocalNotificationsPlugin(),
    notification.snoozeUntil(DateTime.now().add(_snoozeDuration)),
  );
}

/// Bildirimi kesin zamanlı kurar; telefon uykudayken de çalar.
Future<void> _schedule(
  FlutterLocalNotificationsPlugin plugin,
  ReminderNotification notification,
) async {
  final canBeExact = await plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.canScheduleExactNotifications();

  await plugin.zonedSchedule(
    id: notification.id,
    title: notification.title,
    body: notification.body,
    // Mutlak bir an olduğu için telefonun saat diliminden bağımsızdır.
    scheduledDate: tz.TZDateTime.from(notification.at, tz.UTC),
    notificationDetails: _details,
    androidScheduleMode: canBeExact ?? false
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
    payload: notification.encode(),
  );
}

/// Telefonun kendi alarm ve bildirim sistemi. Bildirimler telefonda
/// kurulduğu için uygulama kapalıyken ve internet yokken de gelir.
class LocalNotifications implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();

  @override
  final ValueNotifier<NotificationTarget?> opened = ValueNotifier(null);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Diğer işlemler, hazırlık bitene kadar bekler.
  late final Future<void> _ready = _initialize();

  @override
  Future<void> initialize() => _ready;

  Future<void> _initialize() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: _onOpened,
      onDidReceiveBackgroundNotificationResponse: onNotificationAction,
    );

    // Uygulama kapalıyken bildirime dokunularak açıldıysa.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;

    if (launch != null && launch.didNotificationLaunchApp && response != null) {
      _onOpened(response);
    }
  }

  void _onOpened(NotificationResponse response) => opened.value =
      ReminderNotification.decode(response.id, response.payload)?.target;

  @override
  Future<bool> isAllowed() async {
    await _ready;
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await _ready;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> openSystemSettings() => _plugin.openAppNotificationSettings();

  @override
  Future<void> replaceScheduled(
    List<ReminderNotification> notifications, {
    required int userId,
  }) async {
    await _ready;
    final wanted = {for (final n in notifications) n.id: n};

    for (final pending in await _plugin.pendingNotificationRequests()) {
      final current = ReminderNotification.decode(pending.id, pending.payload);

      if (current != null && current.isSnoozed && current.userId == userId) {
        wanted.remove(pending.id);
        continue;
      }

      if (wanted[pending.id]?.encode() == pending.payload) {
        wanted.remove(pending.id); // değişmemiş
      } else {
        await _plugin.cancel(id: pending.id);
      }
    }

    for (final notification in wanted.values) {
      await _schedule(_plugin, notification);
    }
  }

  @override
  Future<void> clear() async {
    await _ready;
    await _plugin.cancelAll();
  }

  @override
  Future<void> showSample() async {
    await _ready;
    await _plugin.show(
      id: 0,
      title: 'Bildirimler çalışıyor',
      body: 'Hatırlatıcılar etkinliklerden önce böyle görünecek.',
      notificationDetails: _sampleDetails,
    );
  }
}
