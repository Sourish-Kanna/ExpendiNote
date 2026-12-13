import 'package:dynamic_color/dynamic_color.dart';
import 'package:expend_note/constants/app_constants.dart';
import 'package:expend_note/repositories/settings_repository.dart';
import 'package:expend_note/screens/analysis/weekly_report_screen.dart';
import 'package:expend_note/screens/new_home_screen.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:expend_note/services/notification_service.dart';
import 'package:expend_note/theme/app_theme.dart';
import 'package:expend_note/theme/app_theme_controller.dart';
import 'package:expend_note/utils/logger.dart';
import 'package:material_ui/material_ui.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final themeController = AppThemeController();

  try {
    await NotificationService.instance.initialize();
  } catch (e, stackTrace) {
    AppLogger.error(
      'Notification service initialization failed.',
      e,
      stackTrace,
    );
  }

  runApp(MyApp(themeController: themeController));
}

class MyApp extends StatelessWidget {
  final AppThemeController themeController;

  const MyApp({super.key, required this.themeController});

  @override
  Widget build(BuildContext context) {
    return AppThemeScope(
      controller: themeController,
      child: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return DynamicColorBuilder(
            builder: (lightDynamic, darkDynamic) {
              ColorScheme? lightScheme;
              ColorScheme? darkScheme;

              if (themeController.customThemeEnabled) {
                lightScheme = ColorScheme.fromSeed(
                  seedColor: themeController.selectedThemeColor.seed,
                  brightness: Brightness.light,
                );

                darkScheme = ColorScheme.fromSeed(
                  seedColor: themeController.selectedThemeColor.seed,
                  brightness: Brightness.dark,
                );
              } else {
                lightScheme =
                    lightDynamic ??
                    ColorScheme.fromSeed(
                      seedColor: themeController.selectedThemeColor.seed,
                      brightness: Brightness.light,
                    );

                darkScheme =
                    darkDynamic ??
                    ColorScheme.fromSeed(
                      seedColor: themeController.selectedThemeColor.seed,
                      brightness: Brightness.dark,
                    );
              }

              return MaterialApp(
                navigatorKey: appNavigatorKey,
                title: 'Expendi Note',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.buildTheme(lightScheme),
                darkTheme: AppTheme.buildTheme(darkScheme),
                themeMode: themeController.themeMode,
                home: const AppInitializationWrapper(),
                builder: (context, child) {
                  final theme = Theme.of(context);

                  return ColoredBox(
                    color: theme.colorScheme.surface,
                    child: SafeArea(child: child!),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class AppThemeScope extends InheritedNotifier<AppThemeController> {
  const AppThemeScope({
    super.key,
    required AppThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppThemeController of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppThemeScope>()!
        .notifier!;
  }
}

/// Initializes the database and application settings before showing the home
/// screen.
class AppInitializationWrapper extends StatefulWidget {
  const AppInitializationWrapper({super.key});

  @override
  State<AppInitializationWrapper> createState() =>
      _AppInitializationWrapperState();
}

class _AppInitializationWrapperState extends State<AppInitializationWrapper>
    with WidgetsBindingObserver {
  late final Future<void> _initFuture;
  bool _isWeeklyReportOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initFuture = _initializeApp().then((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        NotificationService.instance.registerTapHandler(_handleNotificationTap);
        NotificationService.instance
            .requestFirstLaunchAndroidPermissionIfNeeded();
      });
    });
  }

  void _handleNotificationTap(String? payload) {
    if (payload != NotificationService.weeklyReportPayload) return;
    if (_isWeeklyReportOpen) return;

    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return;

    _isWeeklyReportOpen = true;
    navigator
        .push(
          MaterialPageRoute(
            settings: const RouteSettings(name: '/weekly-report'),
            builder: (_) => const WeeklyReportScreen(),
          ),
        )
        .whenComplete(() {
          _isWeeklyReportOpen = false;
        });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _onAppResumed();
    }
  }

  Future<void> _onAppResumed() async {
    await SettingsRepository.updateLastAppOpenedAt();

    final notificationsEnabled =
        await SettingsRepository.areWeeklyNotificationsEnabled();

    try {
      await NotificationService.instance.synchronizeWeeklyNotifications(
        enabled: notificationsEnabled,
      );
      AppLogger.info('App resumed lifecycle sync completed.');
    } catch (e, stackTrace) {
      AppLogger.error(
        'Notification synchronization failed on app resume.',
        e,
        stackTrace,
      );
    }
  }

  Future<void> _initializeApp() async {
    await DatabaseService.instance.database;
    await AppConstants.init();

    await SettingsRepository.updateLastAppOpenedAt();

    final notificationsEnabled =
        await SettingsRepository.areWeeklyNotificationsEnabled();

    try {
      await NotificationService.instance.synchronizeWeeklyNotifications(
        enabled: notificationsEnabled,
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        'Notification synchronization failed during app initialization.',
        e,
        stackTrace,
      );
    }

    AppLogger.info('Application initialization completed.');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          AppLogger.error(
            'Application initialization failed.',
            snapshot.error,
            snapshot.stackTrace,
          );

          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48),
                    const SizedBox(height: 16),
                    const Text(
                      'Unable to initialize ExpendiNote.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      snapshot.error.toString(),
                      textAlign: TextAlign.center,
                    ),
                    // const SizedBox(height: 16),
                    // FilledButton(
                    //   onPressed: () {
                    //     setState(() {
                    //       // Rebuild the FutureBuilder with a new future.
                    //       // The actual retry is assigned below.
                    //     });
                    //   },
                    //   child: const Text('Retry'),
                    // ),
                  ],
                ),
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.done) {
          return const NewHomeScreen();
        }

        return const Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Loading...'),
                Text('Please wait'),
              ],
            ),
          ),
        );
      },
    );
  }
}
