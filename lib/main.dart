import 'package:dynamic_color/dynamic_color.dart';
import 'package:expend_note/constants/app_constants.dart';
import 'package:expend_note/screens/new_home_screen.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:expend_note/services/notification_service.dart';
import 'package:expend_note/repositories/settings_repository.dart';
import 'package:expend_note/theme/app_theme.dart';
import 'package:expend_note/theme/app_theme_controller.dart';
import 'package:expend_note/utils/logger.dart';
import 'package:material_ui/material_ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeController = AppThemeController();
  await NotificationService.instance.initialize();
  final notificationsEnabled =
      await SettingsRepository.areWeeklyNotificationsEnabled();
  if (notificationsEnabled) {
    await NotificationService.instance.requestPermission();
    await NotificationService.instance.setWeeklyNotificationsEnabled(
      enabled: true,
    );
  }
  await SettingsRepository.updateLastAppOpenedAt();
  AppLogger.info('Startup test notification requested.');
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
                title: 'Expendi Note',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.buildTheme(lightScheme),
                darkTheme: AppTheme.buildTheme(darkScheme),
                themeMode: themeController.themeMode,
                home: const AppInitializationWrapper(),
                builder: (context, child) {
                  return Builder(
                    builder: (context) {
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

/// A wrapper widget that handles asynchronous database setup smoothly
/// while keeping the UI thread responsive.
class AppInitializationWrapper extends StatefulWidget {
  const AppInitializationWrapper({super.key});

  @override
  State<AppInitializationWrapper> createState() =>
      _AppInitializationWrapperState();
}

class _AppInitializationWrapperState extends State<AppInitializationWrapper> {
  late Future<void> _initFuture;

  @override
  void initState() {
    super.initState();
    // Trigger database and app constants init after frame rendering schedule starts
    _initFuture = Future.wait([
      DatabaseService.instance.database,
      AppConstants.init(),
    ]).then((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          return const NewHomeScreen();
        }

        return const Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: .center,
              crossAxisAlignment: .center,
              children: [
                CircularProgressIndicator(),
                Text("Loading..."),
                Text("Please Wait"),
              ],
            ),
          ),
        );
      },
    );
  }
}
