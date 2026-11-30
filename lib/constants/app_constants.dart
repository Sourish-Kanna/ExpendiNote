import 'package:package_info_plus/package_info_plus.dart';

class AppConstants {
  static String _cachedVersion = '2.0.3-dev';
  static PackageInfo? _packageInfo;

  /// Returns the current app version string (including build number if available, e.g. '2.0.1+1-dev').
  static String get appVersion {
    if (_packageInfo != null) {
      final v = _packageInfo!.version;
      return v;
    }
    return _cachedVersion;
  }

  /// Returns the current app package name (e.g. 'com.sourish.expend_note').
  static String get packageName {
    if (_packageInfo != null) {
      return _packageInfo!.packageName;
    }
    return 'com.sourish.expend_note';
  }

  /// Returns the underlying [PackageInfo] instance if loaded.
  static PackageInfo? get packageInfo => _packageInfo;

  /// Asynchronously retrieves the latest app version using package_info_plus.
  static Future<String> getAppVersion() async {
    try {
      _packageInfo = await PackageInfo.fromPlatform();
      final v = _packageInfo!.version;
      _cachedVersion = v;
      return _cachedVersion;
    } catch (_) {
      return _cachedVersion;
    }
  }

  /// Initializes AppConstants asynchronously (e.g. during app startup).
  static Future<void> init() async {
    await getAppVersion();
  }
}

class ExportConstants {
  static const String backupFormatName = 'ExpendiNote Backup';
  static const int currentExportVersion = 1;
}
