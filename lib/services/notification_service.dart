import 'package:expend_note/utils/logger.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    AppLogger.info('Notification service initialization started.');
    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );

      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _notifications.initialize(settings: settings);
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      AppLogger.info(
        'Notification service initialized. Timezone set to Asia/Kolkata.',
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        'Notification service initialization failed.',
        e,
        stackTrace,
      );
      rethrow;
    }
  }

  Future<void> requestPermission() async {
    AppLogger.info('Requesting notification permissions.');
    try {
      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      final androidPermission = await androidPlugin
          ?.requestNotificationsPermission();
      AppLogger.info(
        'Android notification permission result: $androidPermission',
      );

      final iosPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

      final iosPermission = await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      AppLogger.info('iOS notification permission result: $iosPermission');
    } catch (e, stackTrace) {
      AppLogger.error('Notification permission request failed.', e, stackTrace);
      rethrow;
    }
  }

  Future<void> scheduleWeeklyNotification() async {
    final scheduledDate = _nextSundayAt10AM();
    AppLogger.info('Scheduling weekly notification for $scheduledDate.');
    try {
      await _notifications.zonedSchedule(
        id: 1,
        scheduledDate: scheduledDate,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'weekly_spending',
            'Weekly Spending Reports',
            channelDescription: 'Weekly spending summary notifications',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        title: 'Your Weekly Spending Report',
        body: 'Your spending summary for the previous week is ready.',
      );
      AppLogger.info('Weekly notification scheduled successfully.');
    } catch (e, stackTrace) {
      AppLogger.error('Failed to schedule weekly notification.', e, stackTrace);
      rethrow;
    }
  }

  tz.TZDateTime _nextSundayAt10AM() {
    final now = tz.TZDateTime.now(tz.local);

    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      10,
    );

    while (scheduledDate.weekday != DateTime.sunday ||
        !scheduledDate.isAfter(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    return scheduledDate;
  }

  Future<void> cancelWeeklyNotification() async {
    AppLogger.info('Cancelling weekly notification.');
    await _notifications.cancel(id: 1);
  }

  Future<void> showWeeklyNotification({
    required String title,
    required String body,
  }) async {
    AppLogger.info('Displaying test notification.');
    try {
      await _notifications.show(
        id: 2,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'weekly_spending',
            'Weekly Spending Reports',
            channelDescription: 'Weekly spending summary notifications',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
      AppLogger.info('Test notification displayed successfully.');
    } catch (e, stackTrace) {
      AppLogger.error('Failed to display test notification.', e, stackTrace);
      rethrow;
    }
  }

  Future<void> setWeeklyNotificationsEnabled({required bool enabled}) async {
    AppLogger.info('Weekly notifications enabled setting: $enabled.');
    if (enabled) {
      await scheduleWeeklyNotification();
    } else {
      await cancelWeeklyNotification();
    }
  }
}
