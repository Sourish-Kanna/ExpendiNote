import 'dart:io';

import 'package:expend_note/utils/logger.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const int weeklyNotificationId = 1;
  static const String weeklyChannelId = 'weekly_spending';

  static const AndroidNotificationChannel _weeklyChannel =
      AndroidNotificationChannel(
        weeklyChannelId,
        'Weekly Spending Reports',
        description: 'Weekly spending summary notifications',
        importance: Importance.high,
      );

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    AppLogger.info('Initializing notification service.');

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

    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

    if (Platform.isAndroid) {
      await _createWeeklyChannel();
    }

    _initialized = true;
    AppLogger.info('Notification service initialized.');
  }

  Future<void> _createWeeklyChannel() async {
    final androidPlugin = _androidPlugin;

    await androidPlugin?.createNotificationChannel(_weeklyChannel);
  }

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin {
    return _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
  }

  /// Requests notification permission on iOS.
  /// Android permission is handled by permission_handler in SettingsScreen.
  Future<void> requestIOSPermission() async {
    if (!Platform.isIOS) return;

    final iosPlugin = _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();

    await iosPlugin?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Checks whether Android app-level notifications are enabled.
  Future<bool> areAndroidNotificationsEnabled() async {
    if (!Platform.isAndroid) return true;

    final enabled = await _androidPlugin?.areNotificationsEnabled();

    return enabled ?? false;
  }

  /// Checks whether the Weekly Spending Reports channel is enabled.
  Future<bool> isWeeklyChannelEnabled() async {
    if (!Platform.isAndroid) return true;

    final channels = await _androidPlugin?.getNotificationChannels();

    if (channels == null) return false;

    final channel = channels.cast<AndroidNotificationChannel?>().firstWhere(
      (item) => item?.id == weeklyChannelId,
      orElse: () => null,
    );

    // A missing channel is not expected after initialization.
    if (channel == null) return false;

    return channel.importance != Importance.none;
  }

  /// Checks all relevant system notification controls.
  Future<bool> canSendNotifications() async {
    if (Platform.isAndroid) {
      final appEnabled = await areAndroidNotificationsEnabled();

      if (!appEnabled) return false;

      return isWeeklyChannelEnabled();
    }

    if (Platform.isIOS) {
      final status = await Permission.notification.status;

      return status.isGranted || status.isProvisional;
    }

    return true;
  }

  Future<void> scheduleWeeklyNotification() async {
    await initialize();

    final scheduledDate = _nextSundayAt10AM();

    AppLogger.info('Scheduling weekly notification for $scheduledDate.');

    await _notifications.zonedSchedule(
      id: weeklyNotificationId,
      scheduledDate: scheduledDate,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          weeklyChannelId,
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

    AppLogger.info('Weekly notification scheduled.');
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
    await _notifications.cancel(id: weeklyNotificationId);

    AppLogger.info('Weekly notification cancelled.');
  }

  /// Reconciles the saved preference with the current system permission.
  ///
  /// Does not request permission. Permission requests must be initiated
  /// by the user from Settings.
  Future<void> synchronizeWeeklyNotifications({required bool enabled}) async {
    await initialize();

    if (!enabled) {
      await cancelWeeklyNotification();
      return;
    }

    if (Platform.isAndroid || Platform.isIOS) {
      final allowed = await canSendNotifications();

      if (!allowed) {
        await cancelWeeklyNotification();
        AppLogger.warning(
          'Weekly notifications are enabled in app preferences, '
          'but system notification access is disabled.',
        );
        return;
      }
    }

    await scheduleWeeklyNotification();
  }

  /// Test notification helper.
  Future<void> showWeeklyNotification({
    required String title,
    required String body,
  }) async {
    await _notifications.show(
      id: 2,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          weeklyChannelId,
          'Weekly Spending Reports',
          channelDescription: 'Weekly spending summary notifications',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }
}
