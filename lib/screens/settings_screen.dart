import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../constants/app_constants.dart';
import '../main.dart';
import '../repositories/settings_repository.dart';
import '../repositories/transaction_repository.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../services/import_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_shapes.dart';
import '../widgets/app_snackbar.dart';
import 'category/category_management_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _weeklyNotificationsEnabled = true;
  bool _isLoadingNotificationSetting = true;
  bool _isUpdatingNotificationSetting = false;
  bool _waitingForNotificationSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadNotificationSetting();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForNotificationSettings) {
      _waitingForNotificationSettings = false;
      _completeNotificationEnable();
    }
  }

  Future<void> _loadNotificationSetting() async {
    try {
      final enabled = await SettingsRepository.areWeeklyNotificationsEnabled();

      if (!mounted) return;

      setState(() {
        _weeklyNotificationsEnabled = enabled;
        _isLoadingNotificationSetting = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingNotificationSetting = false;
      });

      AppSnackBar.show(
        context,
        message: 'Could not load notification preference: $e',
      );
    }
  }

  Future<bool> _requestNotificationPermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();

      return status.isGranted;
    }

    if (Platform.isIOS) {
      final status = await Permission.notification.request();

      if (status.isGranted || status.isProvisional) {
        await NotificationService.instance.requestIOSPermission();
        return true;
      }

      return false;
    }

    return true;
  }

  Future<void> _updateNotificationSetting(bool enabled) async {
    if (_isUpdatingNotificationSetting) return;

    setState(() {
      _isUpdatingNotificationSetting = true;
    });

    try {
      if (!enabled) {
        await SettingsRepository.setWeeklyNotificationsEnabled(enabled: false);

        await NotificationService.instance.synchronizeWeeklyNotifications(
          enabled: false,
        );

        if (!mounted) return;

        setState(() {
          _weeklyNotificationsEnabled = false;
        });

        return;
      }

      final permissionGranted = await _requestNotificationPermission();

      if (!permissionGranted) {
        await _showNotificationSettingsDialog();
        return;
      }

      await NotificationService.instance.initialize();

      // Ensure the Android channel exists before checking its status.
      // Existing disabled channels must be enabled by the user in Android.
      final systemEnabled = await NotificationService.instance
          .canSendNotifications();

      if (!systemEnabled) {
        await _showNotificationSettingsDialog();
        return;
      }

      await _enableWeeklyNotifications();
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          message: 'Could not update notification setting: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingNotificationSetting = false;
        });
      }
    }
  }

  Future<void> _showNotificationSettingsDialog() async {
    if (!mounted) return;

    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Notifications Disabled'),
        content: const Text(
          'Allow notifications for ExpendiNote to receive weekly '
          'spending reports. You can enable them in app settings.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Not Now'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );

    if (openSettings == true) {
      _waitingForNotificationSettings = true;
      await openAppSettings();
    }
  }

  Future<void> _completeNotificationEnable() async {
    if (!mounted) return;

    setState(() {
      _isUpdatingNotificationSetting = true;
    });

    try {
      final permissionGranted = await Permission.notification.status;

      if (!permissionGranted.isGranted && !permissionGranted.isProvisional) {
        if (!mounted) return;
        AppSnackBar.show(
          context,
          message: 'Notification permission is still disabled.',
        );
        return;
      }

      final systemEnabled = await NotificationService.instance
          .canSendNotifications();

      if (!systemEnabled) {
        if (!mounted) return;
        AppSnackBar.show(
          context,
          message:
              'Enable the Weekly Spending Reports channel in Android settings.',
        );
        return;
      }

      await _enableWeeklyNotifications();
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          message: 'Could not verify notification settings: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingNotificationSetting = false;
        });
      }
    }
  }

  Future<void> _enableWeeklyNotifications() async {
    await NotificationService.instance.synchronizeWeeklyNotifications(
      enabled: true,
    );

    await SettingsRepository.setWeeklyNotificationsEnabled(enabled: true);

    if (!mounted) return;

    setState(() {
      _weeklyNotificationsEnabled = true;
    });

    AppSnackBar.show(context, message: 'Weekly spending reports enabled.');
  }

  @override
  Widget build(BuildContext context) {
    final themeController = AppThemeScope.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Settings',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        backgroundColor: colorScheme.surface,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Appearance
          _buildSectionHeader(context, 'Appearance'),
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(borderRadius: AppShapes.largeRadius),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_medium),
                  title: const Text('Theme Mode'),
                  subtitle: Text(_getThemeModeName(themeController.themeMode)),
                  onTap: () => _showThemeModeDialog(context, themeController),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(AppShapes.radiusLarge),
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.palette),
                  title: const Text('Use Custom Theme'),
                  subtitle: const Text('Override system or dynamic colors'),
                  value: themeController.customThemeEnabled,
                  onChanged: (value) =>
                      themeController.setCustomThemeEnabled(value),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(AppShapes.radiusLarge),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Theme Color
          _buildSectionHeader(context, 'Theme Color'),
          Opacity(
            opacity: themeController.customThemeEnabled ? 1.0 : 0.5,
            child: Card(
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: AbsorbPointer(
                absorbing: !themeController.customThemeEnabled,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 12,
                        children: AppThemeColor.values.map((themeColor) {
                          final isSelected =
                              themeController.selectedThemeColor == themeColor;
                          return Tooltip(
                            message: themeColor.name,
                            child: InkWell(
                              onTap: () => themeController
                                  .setSelectedThemeColor(themeColor),
                              borderRadius: BorderRadius.circular(24),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? colorScheme.primary
                                        : Colors.transparent,
                                    width: 3,
                                  ),
                                ),
                                child: CircleAvatar(
                                  backgroundColor: themeColor.seed,
                                  radius: 22,
                                  child: isSelected
                                      ? Icon(
                                          Icons.check,
                                          color:
                                              themeColor.seed
                                                      .computeLuminance() >
                                                  0.5
                                              ? Colors.black
                                              : Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      if (!themeController.customThemeEnabled)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            'Enable "Use Custom Theme" to change color',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.outline,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          // Preferences
          _buildSectionHeader(context, 'Preferences'),
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(borderRadius: AppShapes.largeRadius),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Weekly Spending Reports'),
                  subtitle: Text(
                    _isUpdatingNotificationSetting
                        ? 'Updating notification settings...'
                        : 'Get a spending summary every Sunday at 10:00 AM',
                  ),
                  value: _weeklyNotificationsEnabled,
                  onChanged:
                      _isLoadingNotificationSetting ||
                          _isUpdatingNotificationSetting
                      ? null
                      : _updateNotificationSetting,
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
                ListTile(
                  leading: const Icon(Icons.category),
                  title: const Text('Categories'),
                  subtitle: const Text('Manage your spending categories'),
                  trailing: const Icon(Icons.chevron_right),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppShapes.largeRadius,
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CategoryManagementScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          // Data Management
          _buildSectionHeader(context, 'Data Management'),
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(borderRadius: AppShapes.largeRadius),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: const Text('Backup Data'),
                  subtitle: const Text('Create and share a JSON backup file'),
                  onTap: () => _backupData(context),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(AppShapes.radiusLarge),
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore Data'),
                  subtitle: const Text('Restore data from a JSON backup file'),
                  onTap: () => _restoreData(context),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
                ListTile(
                  leading: const Icon(Icons.table_chart),
                  title: const Text('Export CSV'),
                  subtitle: const Text('Export transactions to CSV file'),
                  onTap: () => _exportCSV(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(AppShapes.radiusLarge),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          // About
          _buildSectionHeader(context, 'About'),
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(borderRadius: AppShapes.largeRadius),
            child: ListTile(
              leading: const Icon(Icons.info),
              title: const Text('Expendi Note'),
              subtitle: FutureBuilder<String>(
                future: AppConstants.getAppVersion(),
                builder: (context, snapshot) {
                  final version = snapshot.data ?? AppConstants.appVersion;
                  return Text('Version $version');
                },
              ),
              onLongPress: () {
                HapticFeedback.mediumImpact();
                final packageName = AppConstants.packageName;
                AppSnackBar.show(
                  context,
                  message: 'Package name: $packageName',
                );
              },
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(
                  Radius.circular(AppShapes.radiusLarge),
                ),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 12, top: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Future<void> _backupData(BuildContext context) async {
    try {
      final result = await BackupService().createBackupFile();

      if (!context.mounted) return;

      AppSnackBar.show(
        context,
        message: 'Backup created successfully\nSaved to ${result.displayPath}',
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Share',
          onPressed: () {
            SharePlus.instance.share(
              ShareParams(
                files: [
                  XFile.fromData(
                    Uint8List.fromList(utf8.encode(result.content)),
                    name: result.fileName,
                    mimeType: 'application/json',
                  ),
                ],
                subject: 'ExpendiNote Backup',
              ),
            );
          },
        ),
      );
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.show(context, message: 'Backup failed: $e');
      }
    }
  }

  Future<void> _restoreData(BuildContext context) async {
    final importService = ImportService();
    final existingCount = await importService.getCurrentTransactionCount();

    if (!context.mounted) return;

    RestoreMode mode = RestoreMode.replaceExistingTransactions;

    if (existingCount > 0) {
      final formattedCount = NumberFormat('#,##0').format(existingCount);
      final selectedMode = await showDialog<RestoreMode>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Existing Transactions Found'),
          content: Text(
            'You currently have $formattedCount transactions. Choose how to restore the backup.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, RestoreMode.merge),
              child: const Text('Merge'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                RestoreMode.replaceExistingTransactions,
              ),
              child: const Text('Remove & Restore'),
            ),
          ],
        ),
      );

      if (selectedMode == null || !context.mounted) return;
      mode = selectedMode;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restore Data?'),
          content: const Text(
            'Your backup will be restored while keeping ExpendiNote default categories.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );

      if (confirmed != true || !context.mounted) return;
    }

    final restoreResult = await importService.restoreFromJSON(mode: mode);

    if (!context.mounted || restoreResult.isCancelled) return;

    if (restoreResult.isSuccess) {
      final formattedCount = NumberFormat('#,##0')
          .format(restoreResult.transactionsRestored);
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Backup Restored Successfully'),
          content: Text(
            '$formattedCount ${restoreResult.transactionsRestored == 1 ? "transaction" : "transactions"} imported.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else if (restoreResult.isUnsupportedVersion) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Unsupported backup version'),
          content: const Text(
            'This backup was created with a newer version of ExpendiNote. Please update the app to import this backup.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restore Failed'),
          content: Text(
            restoreResult.errorMessage ?? 'An unknown error occurred.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _exportCSV(BuildContext context) async {
    final data = await TransactionRepository.getAllTransactions();

    if (data.isEmpty) {
      if (context.mounted) {
        AppSnackBar.show(context, message: 'No data to export');
      }
      return;
    }

    try {
      final result = await ExportService().exportToCSV(data);

      if (!context.mounted) return;

      AppSnackBar.show(
        context,
        message: 'CSV exported successfully\nSaved to ${result.displayPath}',
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Share',
          onPressed: () {
            SharePlus.instance.share(
              ShareParams(
                files: [
                  XFile.fromData(
                    Uint8List.fromList(utf8.encode(result.content)),
                    name: result.fileName,
                    mimeType: 'text/csv',
                  ),
                ],
                subject: 'Transactions Export',
              ),
            );
          },
        ),
      );
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.show(context, message: 'CSV export failed: $e');
      }
    }
  }

  String _getThemeModeName(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'System';
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
    }
  }

  void _showThemeModeDialog(BuildContext context, dynamic controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Theme Mode'),
        content: RadioGroup<ThemeMode>(
          groupValue: controller.themeMode,
          onChanged: (value) {
            if (value != null) {
              controller.setThemeMode(value);
              Navigator.pop(context);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: ThemeMode.values.map((mode) {
              return RadioListTile<ThemeMode>(
                title: Text(_getThemeModeName(mode)),
                value: mode,
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
