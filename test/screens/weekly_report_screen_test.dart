import 'package:expend_note/models/weekly_report.dart';
import 'package:expend_note/screens/analysis/weekly_report_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

WeeklyReport _buildSampleReport({
  required DateTime weekStart,
  double latestTotal = 450.0,
  double previousTotal = 300.0,
  SpendingDirection direction = SpendingDirection.increased,
  double? percentageDifference = 50.0,
  int txCount = 3,
  List<CategorySpending>? topCategories,
  List<CategoryComparison>? categoryComparisons,
}) {
  final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
  final prevStart = DateTime(weekStart.year, weekStart.month, weekStart.day - 7);
  final daily = List.generate(7, (i) {
    final day = DateTime(weekStart.year, weekStart.month, weekStart.day + i);
    return DailySpending(date: day, total: i == 0 ? latestTotal : 0.0, transactionCount: i == 0 ? txCount : 0);
  });

  final trend = List.generate(12, (i) {
    final s = DateTime(weekStart.year, weekStart.month, weekStart.day - ((11 - i) * 7));
    final e = DateTime(s.year, s.month, s.day + 7);
    return WeeklyTrendItem(
      startDate: s,
      endDate: e,
      totalSpending: i == 11 ? latestTotal : 100.0 * (i % 3),
      transactionCount: i == 11 ? txCount : (i % 3),
    );
  });

  return WeeklyReport(
    latestWeekStart: weekStart,
    latestWeekEnd: weekEnd,
    previousWeekStart: prevStart,
    previousWeekEnd: weekStart,
    latestWeekTotal: latestTotal,
    previousWeekTotal: previousTotal,
    absoluteDifference: latestTotal - previousTotal,
    percentageDifference: percentageDifference,
    direction: direction,
    latestWeekTransactionCount: txCount,
    previousWeekTransactionCount: previousTotal > 0 ? 2 : 0,
    dailySpending: daily,
    topCategories:
        topCategories ??
        const [
          CategorySpending(categoryId: 1, categoryName: 'Food', total: 300.0, transactionCount: 2),
          CategorySpending(categoryId: 2, categoryName: 'Transport', total: 150.0, transactionCount: 1),
        ],
    categoryComparisons:
        categoryComparisons ??
        const [
          CategoryComparison(
            categoryId: 1,
            categoryName: 'Food',
            latestTotal: 300.0,
            previousTotal: 200.0,
            absoluteDifference: 100.0,
            percentageDifference: 50.0,
            direction: SpendingDirection.increased,
          ),
          CategoryComparison(
            categoryId: 2,
            categoryName: 'Transport',
            latestTotal: 150.0,
            previousTotal: 0.0,
            absoluteDifference: 150.0,
            percentageDifference: null,
            direction: SpendingDirection.startedFromZero,
          ),
        ],
    twelveWeekTrend: trend,
  );
}

void main() {
  // Wednesday, Oct 14, 2026 -> latest completed week is Sun Oct 4 - Sat Oct 10, 2026
  final referenceWednesday = DateTime(2026, 10, 14);
  final latestCompletedStart = DateTime(2026, 10, 4);
  final previousCompletedStart = DateTime(2026, 9, 27);

  testWidgets('displays latest completed week by default and disables next-week button', (tester) async {
    final requestedRefs = <DateTime>[];

    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyReportScreen(
          initialReferenceDate: referenceWednesday,
          reportLoader: (ref) async {
            requestedRefs.add(ref);
            return _buildSampleReport(weekStart: latestCompletedStart);
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Oct 4 – Oct 10, 2026'), findsOneWidget);
    expect(find.text('Latest completed week'), findsOneWidget);
    expect(find.text('₹450.00'), findsOneWidget);
    expect(find.text('+₹150.00 (50.0%) vs previous week'), findsOneWidget);
    expect(find.text('Food'), findsNWidgets(2));
    expect(find.text('Transport'), findsNWidgets(2));
    expect(find.text('New (+₹150.00)'), findsOneWidget);
    expect(find.text('12-Week Trend'), findsOneWidget);

    final nextButton = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right));
    expect(nextButton.onPressed, isNull);
    expect(requestedRefs.single, DateTime(2026, 10, 11));
  });

  testWidgets('navigates to previous week and back to latest completed week', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyReportScreen(
          initialReferenceDate: referenceWednesday,
          reportLoader: (ref) async {
            final targetStart = DateTime(ref.year, ref.month, ref.day - 7);
            if (targetStart == previousCompletedStart) {
              return _buildSampleReport(
                weekStart: previousCompletedStart,
                latestTotal: 300.0,
                previousTotal: 0.0,
                direction: SpendingDirection.startedFromZero,
                percentageDifference: null,
              );
            }
            return _buildSampleReport(weekStart: latestCompletedStart);
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await tester.pumpAndSettle();

    expect(find.text('Sep 27 – Oct 3, 2026'), findsOneWidget);
    expect(find.text('Latest completed week'), findsNothing);
    expect(find.text('₹300.00'), findsWidgets);
    expect(find.text('+₹300.00 vs ₹0.00 previous week'), findsOneWidget);

    final nextButton = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right));
    expect(nextButton.onPressed, isNotNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_right));
    await tester.pumpAndSettle();

    expect(find.text('Oct 4 – Oct 10, 2026'), findsOneWidget);
    expect(find.text('Latest completed week'), findsOneWidget);
  });

  testWidgets('swiping horizontally changes weeks', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyReportScreen(
          initialReferenceDate: referenceWednesday,
          reportLoader: (ref) async {
            final targetStart = DateTime(ref.year, ref.month, ref.day - 7);
            if (targetStart == previousCompletedStart) {
              return _buildSampleReport(weekStart: previousCompletedStart);
            }
            return _buildSampleReport(weekStart: latestCompletedStart);
          },
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Oct 4 – Oct 10, 2026'), findsOneWidget);

    // Swipe right -> previous week
    await tester.drag(find.byType(WeeklyReportScreen), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Sep 27 – Oct 3, 2026'), findsOneWidget);

    // Swipe left -> next week
    await tester.drag(find.byType(WeeklyReportScreen), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Oct 4 – Oct 10, 2026'), findsOneWidget);
  });

  testWidgets('disables previous week button when reaching 12-week history limit', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyReportScreen(
          initialReferenceDate: referenceWednesday,
          reportLoader: (ref) async {
            final targetStart = DateTime(ref.year, ref.month, ref.day - 7);
            return _buildSampleReport(weekStart: targetStart);
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    for (var i = 0; i < 12; i++) {
      await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
      await tester.pumpAndSettle();
    }

    final prevButton = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_left));
    expect(prevButton.onPressed, isNull);
  });

  testWidgets('renders empty-week state when there are no transactions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyReportScreen(
          initialReferenceDate: referenceWednesday,
          reportLoader: (ref) async => _buildSampleReport(
            weekStart: latestCompletedStart,
            latestTotal: 0.0,
            previousTotal: 0.0,
            direction: SpendingDirection.unchanged,
            percentageDifference: 0.0,
            txCount: 0,
            topCategories: const [],
            categoryComparisons: const [],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('No eligible spending this week'), findsOneWidget);
    expect(find.text('No spending in either week'), findsOneWidget);
    expect(find.text('12-Week Trend'), findsOneWidget);
  });

  testWidgets('renders error state and retries on tap', (tester) async {
    var shouldFail = true;

    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyReportScreen(
          initialReferenceDate: referenceWednesday,
          reportLoader: (ref) async {
            if (shouldFail) {
              throw Exception('db error');
            }
            return _buildSampleReport(weekStart: latestCompletedStart);
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Failed to load weekly report.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('₹450.00'), findsOneWidget);
  });

  testWidgets('renders cleanly in dark theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: WeeklyReportScreen(
          initialReferenceDate: referenceWednesday,
          reportLoader: (ref) async => _buildSampleReport(weekStart: latestCompletedStart),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Weekly Report'), findsOneWidget);
    expect(find.text('₹450.00'), findsOneWidget);
  });
}
