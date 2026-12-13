import 'package:sqflite/sqflite.dart' as sql;

import '../constants/database_constants.dart';
import '../services/database_service.dart';
import '../utils/logger.dart';

class SettingsRepository {
  static const String launchCountKey = 'app_launch_count';

  static const String weeklyNotificationsEnabledKey =
      'weekly_notifications_enabled';

  static const String hasRequestedNotificationPermissionKey =
      'has_requested_notification_permission';

  static const String lastAppOpenedAtKey = 'last_app_opened_at';

  static DatabaseService get _dbService => DatabaseService.instance;

  static Future<void> set(String key, String? value) async {
    final db = await _dbService.database;

    await db.insert(DbTables.settings, {
      'key': key,
      'value': value,
    }, conflictAlgorithm: sql.ConflictAlgorithm.replace);

    AppLogger.debug('Setting $key = $value');
  }

  static Future<String?> get(String key) async {
    final db = await _dbService.database;

    final rows = await db.query(
      DbTables.settings,
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );

    if (rows.isEmpty) return null;

    return rows.first['value'] as String?;
  }

  static Future<int> delete(String key) async {
    final db = await _dbService.database;

    final rows = await db.delete(
      DbTables.settings,
      where: 'key = ?',
      whereArgs: [key],
    );

    AppLogger.debug('Deleting setting $key');

    return rows;
  }

  static Future<bool> getBool(String key, {bool defaultValue = false}) async {
    final value = await get(key);

    if (value == null) return defaultValue;

    return value.toLowerCase() == 'true';
  }

  static Future<void> setBool(String key, bool value) async {
    await set(key, value.toString());
  }

  static Future<int?> getInt(String key) async {
    final value = await get(key);

    if (value == null) return null;

    return int.tryParse(value);
  }

  static Future<bool> areWeeklyNotificationsEnabled() async {
    return getBool(weeklyNotificationsEnabledKey, defaultValue: true);
  }

  static Future<void> setWeeklyNotificationsEnabled({
    required bool enabled,
  }) async {
    await setBool(weeklyNotificationsEnabledKey, enabled);
  }

  static Future<bool> hasRequestedNotificationPermission() async {
    return getBool(hasRequestedNotificationPermissionKey, defaultValue: false);
  }

  static Future<void> setHasRequestedNotificationPermission({
    required bool requested,
  }) async {
    await setBool(hasRequestedNotificationPermissionKey, requested);
  }

  static Future<void> updateLastAppOpenedAt() async {
    await set(lastAppOpenedAtKey, DateTime.now().toIso8601String());
  }

  static Future<DateTime?> getLastAppOpenedAt() async {
    final value = await get(lastAppOpenedAtKey);

    if (value == null) return null;

    return DateTime.tryParse(value);
  }
}
