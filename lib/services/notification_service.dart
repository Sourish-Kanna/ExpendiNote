import 'dart:io';

import 'package:expend_note/models/weekly_report.dart';
import 'package:expend_note/repositories/settings_repository.dart';
import 'package:expend_note/services/weekly_spending_calculator.dart';
import 'package:expend_note/utils/logger.dart';
import 'package:expend_note/utils/weekly_date_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const int weeklyNotificationId = 1;
  static const String weeklyChannelId = 'weekly_spending';
  static const String weeklyReportPayload = 'weekly_report';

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
  bool _isRequestingFirstLaunchPermission = false;
  String? _pendingPayload;
  void Function(String? payload)? _onNotificationTap;

  /// Registers a callback for notification taps and flushes any pending
  /// cold-start payload captured during [initialize].
  void registerTapHandler(void Function(String? payload) handler) {
    _onNotificationTap = handler;
    final pending = _pendingPayload;
    if (pending != null) {
      _pendingPayload = null;
      handler(pending);
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    handleNotificationPayload(response.payload);
  }

  @visibleForTesting
  void handleNotificationPayload(String? payload) {
    if (_onNotificationTap != null) {
      _onNotificationTap!(payload);
    } else {
      _pendingPayload = payload;
    }
  }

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

    await _notifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    final launchDetails = await _notifications
        .getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      _pendingPayload = launchDetails?.notificationResponse?.payload;
    }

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

  /// Formats notification title and body text for normal weekly spending reports.
  static ({String title, String body}) formatWeeklyNotificationContent(
    WeeklyReport report,
  ) {
    const title = 'Your Weekly Spending Report';

    if (report.latestWeekTransactionCount == 0 ||
        report.latestWeekTotal == 0.0) {
      return (
        title: title,
        body: 'No eligible spending recorded for last week.',
      );
    }

    final latestStr = '₹${report.latestWeekTotal.toStringAsFixed(2)}';
    final previousStr = '₹${report.previousWeekTotal.toStringAsFixed(2)}';

    String comparisonText;
    switch (report.direction) {
      case SpendingDirection.startedFromZero:
        comparisonText = 'You spent $latestStr last week.';
        break;
      case SpendingDirection.increased:
        final pctStr = report.percentageDifference != null
            ? '${report.percentageDifference!.toStringAsFixed(0)}%'
            : '';
        comparisonText = pctStr.isNotEmpty
            ? 'You spent $latestStr last week, up $pctStr from $previousStr.'
            : 'You spent $latestStr last week, up from $previousStr.';
        break;
      case SpendingDirection.decreased:
        final pctStr = report.percentageDifference != null
            ? '${report.percentageDifference!.abs().toStringAsFixed(0)}%'
            : '';
        comparisonText = pctStr.isNotEmpty
            ? 'You spent $latestStr last week, down $pctStr from $previousStr.'
            : 'You spent $latestStr last week, down from $previousStr.';
        break;
      case SpendingDirection.unchanged:
        comparisonText = report.previousWeekTotal > 0
            ? 'You spent $latestStr last week, same as the previous week.'
            : 'You spent $latestStr last week.';
        break;
    }

    return (title: title, body: comparisonText);
  }

  /// Formats notification title and body text for inactivity reminder mode.
  static ({String title, String body}) getInactivityReminderContent() {
    return (
      title: 'ExpendiNote Reminder',
      body: 'It\'s been a while since your last log! Open ExpendiNote to stay on top of your spending.',
    );
  }

  Future<void> scheduleWeeklyNotification() async {
    await initialize();

    final scheduledDate = _nextSundayAt10AM();

    AppLogger.info('Scheduling weekly notification for $scheduledDate.');

    final lastActivity = await SettingsRepository.getLastAppOpenedAt();
    final isInactive = WeeklyDateUtils.isUserInactive(
      lastActivity: lastActivity,
    );

    ({String title, String body}) content;

    if (isInactive) {
      content = getInactivityReminderContent();
      AppLogger.info(
        'User is inactive (>3 months). Using inactivity reminder mode.',
      );
    } else {
      WeeklyReport? report;
      try {
        report = await WeeklySpendingCalculator.calculateWeeklyReport();
      } catch (e, stackTrace) {
        AppLogger.error(
          'Failed to calculate weekly report for notification',
          e,
          stackTrace,
        );
      }

      content = report != null
          ? formatWeeklyNotificationContent(report)
          : (
              title: 'Your Weekly Spending Report',
              body: 'Your spending summary for the previous week is ready.',
            );
    }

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
      title: content.title,
      body: content.body,
      payload: weeklyReportPayload,
    );

    AppLogger.info(
      'Weekly notification scheduled (mode: ${isInactive ? "Inactivity Reminder" : "Normal Report"}) with body: "${content.body}".',
    );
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

  /// Requests Android notification permission once on first launch if enabled.
  ///
  /// Does nothing on non-Android platforms, when weekly notifications are
  /// disabled in app preferences, or if the first-launch request was already
  /// attempted.
  Future<void> requestFirstLaunchAndroidPermissionIfNeeded() async {
    if (!Platform.isAndroid) return;
    if (_isRequestingFirstLaunchPermission) return;

    _isRequestingFirstLaunchPermission = true;
    try {
      final enabled = await SettingsRepository.areWeeklyNotificationsEnabled();
      if (!enabled) return;

      final alreadyRequested =
          await SettingsRepository.hasRequestedNotificationPermission();
      if (alreadyRequested) return;

      final status = await Permission.notification.status;
      await SettingsRepository.setHasRequestedNotificationPermission(
        requested: true,
      );

      if (!status.isGranted && !status.isProvisional) {
        await Permission.notification.request();
      }

      await synchronizeWeeklyNotifications(enabled: true);
    } catch (e, stackTrace) {
      AppLogger.error(
        'Failed during first-launch Android notification permission flow.',
        e,
        stackTrace,
      );
    } finally {
      _isRequestingFirstLaunchPermission = false;
    }
  }

  /// Test notification helper.
  Future<void> showWeeklyNotification({String? title, String? body}) async {
    String finalTitle = title ?? 'Your Weekly Spending Report';
    String finalBody =
        body ?? 'Your spending summary for the previous week is ready.';

    if (title == null || body == null) {
      try {
        final lastActivity = await SettingsRepository.getLastAppOpenedAt();
        final isInactive = WeeklyDateUtils.isUserInactive(
          lastActivity: lastActivity,
        );
        final content = isInactive
            ? getInactivityReminderContent()
            : formatWeeklyNotificationContent(
                await WeeklySpendingCalculator.calculateWeeklyReport(),
              );

        if (title == null) finalTitle = content.title;
        if (body == null) finalBody = content.body;
      } catch (e, stackTrace) {
        AppLogger.error(
          'Failed to calculate report for test notification',
          e,
          stackTrace,
        );
      }
    }

    await _notifications.show(
      id: 2,
      title: finalTitle,
      body: finalBody,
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
      payload: weeklyReportPayload,
    );
  }
}
