import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import '../repositories/settings_repository.dart';
import '../utils/logger.dart';
import 'app_colors.dart';

class AppThemeController extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  bool _customThemeEnabled = false;
  AppThemeColor _selectedThemeColor = AppThemeColor.defaultThemeColor;

  AppThemeController() {
    _loadSettings();
  }

  ThemeMode get themeMode => _themeMode;
  bool get customThemeEnabled => _customThemeEnabled;
  AppThemeColor get selectedThemeColor => _selectedThemeColor;

  Future<void> _loadSettings() async {
    final modeStr = await SettingsRepository.get('theme_mode');
    if (modeStr != null) {
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == modeStr,
        orElse: () => ThemeMode.system,
      );
    }

    final customThemePref = await SettingsRepository.get(
      'custom_theme_enabled',
    );
    if (customThemePref == null) {
      // If no preference is saved, check if device supports dynamic colors
      final corePalette = await DynamicColorPlugin.getCorePalette();
      // If no dynamic color support, default to enabling custom theme
      _customThemeEnabled = (corePalette == null);
      // Persist the default choice
      await SettingsRepository.setBool(
        'custom_theme_enabled',
        _customThemeEnabled,
      );
    } else {
      _customThemeEnabled = customThemePref.toLowerCase() == 'true';
    }

    final colorName = await SettingsRepository.get('selected_theme_color');
    _selectedThemeColor = AppThemeColor.fromName(colorName);

    AppLogger.info(
      'Loaded theme settings: mode=$_themeMode, customTheme=$_customThemeEnabled, color=$_selectedThemeColor',
    );

    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await SettingsRepository.set('theme_mode', mode.name);
    AppLogger.info('Theme mode changed to ${mode.name}');
  }

  Future<void> setCustomThemeEnabled(bool enabled) async {
    if (_customThemeEnabled == enabled) return;
    _customThemeEnabled = enabled;
    notifyListeners();
    await SettingsRepository.setBool('custom_theme_enabled', enabled);
    AppLogger.info('Custom theme enabled changed to $enabled');
  }

  Future<void> setSelectedThemeColor(AppThemeColor color) async {
    if (_selectedThemeColor == color) return;
    _selectedThemeColor = color;
    notifyListeners();
    await SettingsRepository.set('selected_theme_color', color.name);
    AppLogger.info('Selected theme color changed to ${color.name}');
  }
}
