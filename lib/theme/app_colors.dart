import 'package:material_ui/material_ui.dart';

enum AppThemeColor {
  blue('Blue', Colors.blue),
  green('Green', Colors.teal),
  purple('Purple', Colors.deepPurple),
  orange('Orange', Colors.deepOrange);

  final String name;
  final Color seed;

  const AppThemeColor(this.name, this.seed);

  static AppThemeColor get defaultThemeColor => AppThemeColor.blue;

  static AppThemeColor fromName(String? name) {
    return AppThemeColor.values.firstWhere(
      (c) => c.name == name,
      orElse: () => defaultThemeColor,
    );
  }
}
