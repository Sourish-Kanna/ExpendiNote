import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class AppSnackBar extends SnackBar {
  AppSnackBar({
    super.key,
    required String message,
    super.duration = const Duration(seconds: 4),
    super.action,
  }) : super(content: Text(message));

  static void show(
    BuildContext context, {
    required String message,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      AppSnackBar(message: message, duration: duration, action: action),
    );
  }
}
