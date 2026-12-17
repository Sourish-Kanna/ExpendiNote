import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:expend_note/constants/database_constants.dart';
import 'package:expend_note/main.dart';
import 'package:expend_note/models/export_models.dart';
import 'package:expend_note/models/transaction.dart' as txmodel;
import 'package:expend_note/repositories/settings_repository.dart';
import 'package:expend_note/screens/settings_screen.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:expend_note/services/export_service.dart';
import 'package:expend_note/theme/app_theme_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeExportService extends ExportService {
  int exportCalls = 0;
  int generateCalls = 0;
  ExportFormat? lastFormat;
  ExportDateFilter? lastFilter;
  Object? exportError;
  Object? generateError;
  Completer<ExportResult>? exportCompleter;

  final ExportResult result = ExportResult(
    savedLocation: '/downloads/ExpendiNote/test.csv',
    displayPath: 'Downloads/ExpendiNote/test.csv',
    fileName: 'test.csv',
    content: '',
    bytes: Uint8List.fromList([1, 2, 3]),
  );

  @override
  Future<ExportResult> export(
    ExportFormat format,
    List<txmodel.Transaction> transactions,
    ExportDateFilter dateFilter, {
    DateTime? referenceDate,
  }) {
    exportCalls++;
    lastFormat = format;
    lastFilter = dateFilter;
    if (exportError != null) throw exportError!;
    return exportCompleter?.future ?? Future.value(result);
  }

  @override
  Future<Uint8List> generateBytes(
    ExportFormat format,
    List<txmodel.Transaction> transactions,
    ExportDateFilter dateFilter, {
    DateTime? referenceDate,
  }) async {
    generateCalls++;
    lastFormat = format;
    lastFilter = dateFilter;
    if (generateError != null) throw generateError!;
    return Uint8List.fromList([1, 2, 3]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory databaseDirectory;
  late AppThemeController themeController;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    databaseDirectory = Directory.systemTemp.createTempSync(
      'settings_export_test_',
    );
    databaseFactory.setDatabasesPath(databaseDirectory.path);
  });

  setUp(() async {
    await DatabaseService.instance.closeDatabase();
    final dbPath = await getDatabasesPath();
    await databaseFactory.deleteDatabase(p.join(dbPath, DbConfig.databaseFile));
    await DatabaseService.instance.database;
    await SettingsRepository.setBool('custom_theme_enabled', true);
    themeController = AppThemeController();
  });

  tearDown(() async {
    themeController.dispose();
    await DatabaseService.instance.closeDatabase();
  });

  tearDownAll(() async {
    await databaseDirectory.delete(recursive: true);
  });

  final transaction = txmodel.Transaction(
    id: 1,
    title: 'Lunch',
    amount: 12.5,
    date: DateTime.now(),
    categoryName: 'Food',
  );

  Widget createSettings({
    required _FakeExportService exportService,
    ExportTransactionLoader? loadTransactions,
    ExportShareHandler? shareHandler,
  }) {
    return MaterialApp(
      home: AppThemeScope(
        controller: themeController,
        child: SettingsScreen(
          exportService: exportService,
          loadTransactions: loadTransactions ?? () async => [transaction],
          shareHandler: shareHandler,
        ),
      ),
    );
  }

  Future<void> pumpSettings(WidgetTester tester, Widget widget) async {
    await tester.pumpWidget(widget);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> selectDropdownValue(
    WidgetTester tester,
    String key,
    String value,
  ) async {
    final dropdown = find.byKey(ValueKey(key));
    await scrollTo(tester, dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text(value).last);
    await tester.pumpAndSettle();
  }

  Future<void> showExportControls(WidgetTester tester) async {
    await scrollTo(
      tester,
      find.byKey(const ValueKey('settings_export_format')),
    );
  }

  testWidgets('defaults to CSV and Last 30 days', (tester) async {
    final service = _FakeExportService();
    await pumpSettings(tester, createSettings(exportService: service));
    await showExportControls(tester);

    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('Last 30 days'), findsOneWidget);
  });

  testWidgets('allows selecting each export format', (tester) async {
    final service = _FakeExportService();
    await pumpSettings(tester, createSettings(exportService: service));

    for (final format in ExportFormat.values) {
      await selectDropdownValue(
        tester,
        'settings_export_format',
        format.name.toUpperCase(),
      );
      expect(find.text(format.name.toUpperCase()), findsOneWidget);
    }
  });

  testWidgets('allows selecting every date filter', (tester) async {
    final service = _FakeExportService();
    await pumpSettings(tester, createSettings(exportService: service));

    const options = [
      ('Last 7 days', 'Last 7 days'),
      ('Last 30 days', 'Last 30 days'),
      ('Last 90 days', 'Last 90 days'),
      ('Specific month', 'Specific month'),
    ];
    for (final (option, label) in options) {
      await selectDropdownValue(tester, 'settings_export_date_filter', option);
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('shows month control only for Specific month', (tester) async {
    final service = _FakeExportService();
    await pumpSettings(tester, createSettings(exportService: service));
    await showExportControls(tester);

    expect(
      find.byKey(const ValueKey('settings_export_month_picker')),
      findsNothing,
    );

    await selectDropdownValue(
      tester,
      'settings_export_date_filter',
      'Specific month',
    );
    expect(
      find.byKey(const ValueKey('settings_export_month_picker')),
      findsOneWidget,
    );

    await selectDropdownValue(
      tester,
      'settings_export_date_filter',
      'Last 7 days',
    );
    expect(
      find.byKey(const ValueKey('settings_export_month_picker')),
      findsNothing,
    );
  });

  testWidgets('export controls remain usable at narrow phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpSettings(
      tester,
      createSettings(exportService: _FakeExportService()),
    );
    await showExportControls(tester);

    expect(find.byKey(const ValueKey('settings_export_save')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings_export_share')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Save uses the saving workflow and shows file location', (
    tester,
  ) async {
    final service = _FakeExportService();
    await pumpSettings(tester, createSettings(exportService: service));
    final saveButton = find.byKey(const ValueKey('settings_export_save'));
    await scrollTo(tester, saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(service.exportCalls, 1);
    expect(service.generateCalls, 0);
    expect(find.textContaining('Saved test.csv'), findsOneWidget);
    expect(
      find.textContaining('/downloads/ExpendiNote/test.csv'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Share generates a file without invoking save and uses metadata',
    (tester) async {
      final service = _FakeExportService();
      ShareParams? sharedParams;
      await pumpSettings(
        tester,
        createSettings(
          exportService: service,
          shareHandler: (params) async {
            sharedParams = params;
            return ShareResult.unavailable;
          },
        ),
      );

      await selectDropdownValue(tester, 'settings_export_format', 'XLSX');
      final shareButton = find.byKey(const ValueKey('settings_export_share'));
      await scrollTo(tester, shareButton);
      await tester.tap(shareButton);
      await tester.pumpAndSettle();

      expect(service.exportCalls, 0);
      expect(service.generateCalls, 1);
      expect(sharedParams!.files, hasLength(1));
      expect(
        sharedParams!.files!.single.mimeType,
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      expect(sharedParams!.fileNameOverrides, [
        'expendinote_transactions_last_30_days.xlsx',
      ]);
    },
  );

  testWidgets('disables both actions while an export is in progress', (
    tester,
  ) async {
    final service = _FakeExportService()
      ..exportCompleter = Completer<ExportResult>();
    await pumpSettings(tester, createSettings(exportService: service));

    final saveButton = find.byKey(const ValueKey('settings_export_save'));
    final shareButton = find.byKey(const ValueKey('settings_export_share'));
    await scrollTo(tester, saveButton);
    await tester.tap(saveButton);
    await tester.pump();

    expect(
      find.byKey(const ValueKey('settings_export_progress')),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(shareButton).onPressed, isNull);
    expect(service.exportCalls, 1);

    service.exportCompleter!.complete(service.result);
    await tester.pumpAndSettle();
    expect(service.exportCalls, 1);
  });

  testWidgets('reports empty exports and operation failures', (tester) async {
    final emptyService = _FakeExportService();
    await pumpSettings(
      tester,
      createSettings(
        exportService: emptyService,
        loadTransactions: () async => [],
      ),
    );

    final saveButton = find.byKey(const ValueKey('settings_export_save'));
    await scrollTo(tester, saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No transactions found for the selected period.'),
      findsOneWidget,
    );

    final failingService = _FakeExportService()
      ..exportError = StateError('storage denied');
    await pumpSettings(tester, createSettings(exportService: failingService));
    await scrollTo(tester, saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save export:'), findsOneWidget);
  });

  testWidgets('reports sharing failures', (tester) async {
    final service = _FakeExportService();
    await pumpSettings(
      tester,
      createSettings(
        exportService: service,
        shareHandler: (_) async => throw StateError('share unavailable'),
      ),
    );
    final shareButton = find.byKey(const ValueKey('settings_export_share'));
    await scrollTo(tester, shareButton);
    await tester.tap(shareButton);
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not share export:'), findsOneWidget);
  });
}
