import 'dart:io';

import 'package:expend_note/constants/database_constants.dart';
import 'package:expend_note/models/category.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/repositories/category_repository.dart';
import 'package:expend_note/repositories/transaction_repository.dart';
import 'package:expend_note/screens/analysis/unified_summary_screen.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:expend_note/widgets/analytics/analytics_filter_controls.dart';
import 'package:expend_note/widgets/analytics/daily_spending_chart.dart';
import 'package:expend_note/widgets/analytics/monthly_trend_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('unified_summary_test_');
    databaseFactory.setDatabasesPath(tempDir.path);
  });

  setUp(() async {
    await DatabaseService.instance.closeDatabase();
    final dbPath = await getDatabasesPath();
    await databaseFactory.deleteDatabase(p.join(dbPath, DbConfig.databaseFile));
    await DatabaseService.instance.database;

    final catId = await CategoryRepository.createCategory(
      Category(id: 1, name: 'Food', icon: 'restaurant', includeInSpendingAnalysis: true),
    );

    // Insert transaction with very large amount to test overflow handling
    await TransactionRepository.insertTransaction(
      Transaction(
        title: 'Massive Expense',
        amount: 999999999.00,
        date: DateTime.now(),
        categoryId: catId,
        includeInSpendingAnalysis: true,
      ),
    );
  });

  tearDown(() async {
    await DatabaseService.instance.closeDatabase();
  });

  Widget createWidgetUnderTest() {
    return MaterialApp(home: UnifiedSummaryScreen(refreshNotifier: ValueNotifier<int>(0)));
  }

  void configureNarrowViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 800); // Narrow phone width
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('UnifiedSummaryScreen Overflow & Overview Tests', () {
    testWidgets('renders overview card at narrow width with long values without overflow', (tester) async {
      configureNarrowViewport(tester);
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      expect(find.text('Analysis'), findsOneWidget);
      expect(find.text('Total Spending'), findsOneWidget);
      expect(find.text('Total Entries'), findsOneWidget);
      expect(find.text('₹999999999.00'), findsWidgets);
      expect(find.text('1'), findsOneWidget);

      // Verify no overflow exception was thrown
      expect(tester.takeException(), isNull);

      // Verify text widget properties for singleLine and ellipsis
      final spendingTextWidget = tester.widget<Text>(find.text('₹999999999.00').first);
      expect(spendingTextWidget.maxLines, equals(1));
      expect(spendingTextWidget.overflow, equals(TextOverflow.ellipsis));

      final totalSpendingLabel = tester.widget<Text>(find.text('Total Spending'));
      expect(totalSpendingLabel.maxLines, equals(1));
      expect(totalSpendingLabel.overflow, equals(TextOverflow.ellipsis));
    });

    testWidgets('removes export action from UnifiedSummaryScreen AppBar', (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      expect(find.byIcon(Icons.share), findsNothing);
      expect(find.byTooltip('Share CSV'), findsNothing);
    });

    testWidgets('refreshes metrics when switching filter modes and date ranges', (tester) async {
      final now = DateTime.now();
      await tester.runAsync(() async {
        final investCatId = await CategoryRepository.createCategory(
          Category(name: 'Investment', includeInSpendingAnalysis: false),
        );
        await TransactionRepository.insertTransaction(
          Transaction(title: 'SIP', amount: 500, date: now, categoryId: investCatId, includeInSpendingAnalysis: true),
        );
      });

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      // Included only: 999999999.00 (1 entry)
      expect(find.text('₹999999999.00'), findsWidgets);
      expect(find.text('1'), findsOneWidget);

      // Switch to Excluded: 500.00 (1 entry)
      await tester.tap(find.byType(AnalyticsTransactionFilterSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluded').last);
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.text('₹500.00'), findsWidgets);
      expect(find.text('1'), findsOneWidget);

      // Switch to All: 1000000499.00 (2 entries)
      await tester.tap(find.byType(AnalyticsTransactionFilterSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.text('₹1000000499.00'), findsWidgets);
      expect(find.text('2'), findsOneWidget);

      // Switch to Last Month: 0.00 (0 entries)
      await tester.tap(find.byType(AnalyticsDateRangeSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last Month').last);
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.text('₹0.00'), findsWidgets);
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('switches between DailySpendingChart and MonthlyTrendChart based on selected range', (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      // Default (This Month): DailySpendingChart should be visible, MonthlyTrendChart should not
      expect(find.byType(DailySpendingChart), findsOneWidget);
      expect(find.byType(MonthlyTrendChart), findsNothing);

      // Switch to 3 Months: MonthlyTrendChart should be visible, DailySpendingChart should not
      await tester.tap(find.byType(AnalyticsDateRangeSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 Months').last);
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      expect(find.byType(MonthlyTrendChart), findsOneWidget);
      expect(find.byType(DailySpendingChart), findsNothing);
    });
  });
}
