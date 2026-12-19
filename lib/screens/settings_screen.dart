import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../constants/app_constants.dart';
import '../main.dart';
import '../models/export_models.dart';
import '../models/transaction.dart' as txmodel;
import '../repositories/settings_repository.dart';
import '../repositories/transaction_repository.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../services/import_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_shapes.dart';
import '../widgets/app_snackbar.dart';
import 'category/category_management_screen.dart';

typedef ExportTransactionLoader = Future<List<txmodel.Transaction>> Function();
typedef ExportShareHandler = Future<ShareResult> Function(ShareParams params);

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.exportService,
    this.loadTransactions,
    this.shareHandler,
  });

  final ExportService? exportService;
  final ExportTransactionLoader? loadTransactions;
  final ExportShareHandler? shareHandler;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

enum _ExportDatePreset { last7Days, last30Days, last90Days, specificMonth }

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _weeklyNotificationsEnabled = true;
  bool _isLoadingNotificationSetting = true;
  bool _isUpdatingNotificationSetting = false;
  bool _waitingForNotificationSettings = false;
  ExportFormat _selectedExportFormat = ExportFormat.csv;
  _ExportDatePreset _selectedDatePreset = _ExportDatePreset.last30Days;
  DateTime _selectedMonth = DateTime.now();
  bool _isExportInProgress = false;
  String? _exportProgressLabel;

  ExportService get _exportService => widget.exportService ?? ExportService();

  static const _exportDatePresets = <_ExportDatePreset>[
    _ExportDatePreset.last7Days,
    _ExportDatePreset.last30Days,
    _ExportDatePreset.last90Days,
    _ExportDatePreset.specificMonth,
  ];

  String _datePresetLabel(_ExportDatePreset preset) {
    return switch (preset) {
      _ExportDatePreset.last7Days => 'Last 7 days',
      _ExportDatePreset.last30Days => 'Last 30 days',
      _ExportDatePreset.last90Days => 'Last 90 days',
      _ExportDatePreset.specificMonth => 'Specific month',
    };
  }

  ExportDateFilter get _selectedDateFilter {
    return switch (_selectedDatePreset) {
      _ExportDatePreset.last7Days => const ExportDateFilter.last7Days(),
      _ExportDatePreset.last30Days => const ExportDateFilter.last30Days(),
      _ExportDatePreset.last90Days => const ExportDateFilter.last90Days(),
      _ExportDatePreset.specificMonth => ExportDateFilter.selectedMonth(
        _selectedMonth.year,
        _selectedMonth.month,
      ),
    };
  }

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
                Padding(
                  padding: const EdgeInsets.all(AppDimensions.paddingCard),
                  child: _buildTransactionExportControls(context),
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

  Widget _buildTransactionExportControls(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Export Transactions',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppDimensions.spacingXs),
        Text(
          'Choose a file format and date range.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppDimensions.spacingMd),
        DropdownButtonFormField<ExportFormat>(
          key: const ValueKey('settings_export_format'),
          initialValue: _selectedExportFormat,
          decoration: const InputDecoration(labelText: 'Format'),
          items: ExportFormat.values
              .map(
                (format) => DropdownMenuItem(
                  value: format,
                  child: Text(format.name.toUpperCase()),
                ),
              )
              .toList(),
          onChanged: _isExportInProgress
              ? null
              : (format) {
                  if (format != null) {
                    setState(() => _selectedExportFormat = format);
                  }
                },
        ),
        const SizedBox(height: AppDimensions.spacingSm),
        DropdownButtonFormField<_ExportDatePreset>(
          key: const ValueKey('settings_export_date_filter'),
          initialValue: _selectedDatePreset,
          decoration: const InputDecoration(labelText: 'Date range'),
          items: _exportDatePresets
              .map(
                (preset) => DropdownMenuItem(
                  value: preset,
                  child: Text(_datePresetLabel(preset)),
                ),
              )
              .toList(),
          onChanged: _isExportInProgress
              ? null
              : (preset) {
                  if (preset != null) {
                    setState(() => _selectedDatePreset = preset);
                  }
                },
        ),
        if (_selectedDatePreset == _ExportDatePreset.specificMonth) ...[
          const SizedBox(height: AppDimensions.spacingSm),
          OutlinedButton.icon(
            key: const ValueKey('settings_export_month_picker'),
            onPressed: _isExportInProgress ? null : _selectExportMonth,
            icon: const Icon(Icons.calendar_month),
            label: Text(DateFormat('MMMM yyyy').format(_selectedMonth)),
          ),
        ],
        if (_isExportInProgress) ...[
          const SizedBox(height: AppDimensions.spacingMd),
          LinearProgressIndicator(
            key: const ValueKey('settings_export_progress'),
            color: colorScheme.primary,
          ),
          const SizedBox(height: AppDimensions.spacingSm),
          Text(
            _exportProgressLabel ?? 'Preparing export...',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: AppDimensions.spacingMd),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('settings_export_save'),
                onPressed: _isExportInProgress
                    ? null
                    : () => _runExport(share: false),
                icon: const Icon(Icons.download),
                label: const Text('Save'),
              ),
            ),
            const SizedBox(width: AppDimensions.spacingSm),
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('settings_export_share'),
                onPressed: _isExportInProgress
                    ? null
                    : () => _runExport(share: true),
                icon: const Icon(Icons.share),
                label: const Text('Share'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _selectExportMonth() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      helpText: 'Select a month',
    );

    if (selectedDate != null && mounted) {
      setState(() {
        _selectedMonth = DateTime(selectedDate.year, selectedDate.month);
      });
    }
  }

  Future<void> _runExport({required bool share}) async {
    if (_isExportInProgress) return;

    final format = _selectedExportFormat;
    final dateFilter = _selectedDateFilter;
    final referenceDate = DateTime.now();
    setState(() {
      _isExportInProgress = true;
      _exportProgressLabel = share
          ? 'Preparing file to share...'
          : 'Saving file...';
    });

    try {
      final transactions =
          await (widget.loadTransactions?.call() ??
              TransactionRepository.getAllTransactions());
      final matchingTransactions = ExportTransactionMapper.filterAndSort(
        transactions,
        dateFilter,
        referenceDate: referenceDate,
      );
      final emptyNote = matchingTransactions.isEmpty
          ? 'No transactions found for the selected period.\n'
          : '';

      if (share) {
        final bytes = await _exportService.generateBytes(
          format,
          transactions,
          dateFilter,
          referenceDate: referenceDate,
        );
        final fileName = ExportFilenameGenerator.generate(format, dateFilter);
        final shareHandler = widget.shareHandler ?? SharePlus.instance.share;
        final result = await shareHandler(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: format.mimeType)],
            fileNameOverrides: [fileName],
            subject: 'Transactions Export',
          ),
        );

        if (!mounted) return;

        final shareMessage = switch (result.status) {
          ShareResultStatus.dismissed => 'Share canceled.',
          ShareResultStatus.unavailable => 'Share sheet is unavailable.',
          ShareResultStatus.success => 'Ready to share $fileName.',
        };
        AppSnackBar.show(
          context,
          message: '$emptyNote$shareMessage',
          duration: const Duration(seconds: 6),
        );
      } else {
        final result = await _exportService.export(
          format,
          transactions,
          dateFilter,
          referenceDate: referenceDate,
        );

        if (!mounted) return;

        final savedLocation = result.savedLocation.isNotEmpty
            ? result.savedLocation
            : result.displayPath;
        AppSnackBar.show(
          context,
          message:
              '${emptyNote}Saved ${result.fileName}\nLocation: $savedLocation',
          duration: const Duration(seconds: 6),
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          message: share
              ? 'Could not share export: $e'
              : 'Could not save export: $e',
          duration: const Duration(seconds: 6),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExportInProgress = false;
          _exportProgressLabel = null;
        });
      }
    }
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace Existing Data?'),
        content: const Text(
          'All current spending data, categories, and settings will be replaced with data from the selected backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace Existing Data'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final restoreResult = await importService.restoreFromJSON();

    if (!context.mounted || restoreResult.isCancelled) return;

    if (restoreResult.isSuccess) {
      final formattedCount = NumberFormat('#,##0')
          .format(restoreResult.transactionsRestored);
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Backup Restored Successfully'),
          content: Text(
            '$formattedCount ${restoreResult.transactionsRestored == 1 ? "transaction" : "transactions"} restored.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      AppSnackBar.show(context, message: 'Backup Imported');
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
