import 'dart:io';

import 'package:expend_note/constants/database_constants.dart';
import 'package:expend_note/repositories/settings_repository.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('settings_repo_test_');
    databaseFactory.setDatabasesPath(tempDir.path);
  });

  setUp(() async {
    await DatabaseService.instance.closeDatabase();
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, DbConfig.databaseFile);
    await databaseFactory.deleteDatabase(path);
  });

  tearDown(() async {
    await DatabaseService.instance.closeDatabase();
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, DbConfig.databaseFile);
    await databaseFactory.deleteDatabase(path);
  });

  group('SettingsRepository notification permission flag', () {
    test('hasRequestedNotificationPermission defaults to false', () async {
      final requested =
          await SettingsRepository.hasRequestedNotificationPermission();
      expect(requested, isFalse);
    });

    test(
      'setHasRequestedNotificationPermission persists across DB reopen',
      () async {
        await SettingsRepository.setHasRequestedNotificationPermission(
          requested: true,
        );

        await DatabaseService.instance.closeDatabase();

        final persisted =
            await SettingsRepository.hasRequestedNotificationPermission();
        expect(persisted, isTrue);
      },
    );

    test(
      'weeklyNotificationsEnabled remains independent of first-request flag',
      () async {
        expect(
          await SettingsRepository.areWeeklyNotificationsEnabled(),
          isTrue,
        );

        await SettingsRepository.setHasRequestedNotificationPermission(
          requested: true,
        );
        expect(
          await SettingsRepository.areWeeklyNotificationsEnabled(),
          isTrue,
        );

        await SettingsRepository.setWeeklyNotificationsEnabled(enabled: false);
        expect(
          await SettingsRepository.areWeeklyNotificationsEnabled(),
          isFalse,
        );
        expect(
          await SettingsRepository.hasRequestedNotificationPermission(),
          isTrue,
        );
      },
    );
  });
}
