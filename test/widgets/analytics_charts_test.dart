import 'package:expend_note/models/analytics_models.dart';
import 'package:expend_note/widgets/analytics/analytics_filter_controls.dart';
import 'package:expend_note/widgets/analytics/category_bar_chart.dart';
import 'package:expend_note/widgets/analytics/category_donut_chart.dart';
import 'package:expend_note/widgets/analytics/monthly_trend_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Analytics filter controls', () {
    testWidgets('AnalyticsTransactionFilterSelector emits all three modes via popup menu', (tester) async {
      var selected = AnalyticsTransactionFilter.includedOnly;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return AnalyticsTransactionFilterSelector(
                  selectedFilter: selected,
                  onFilterChanged: (f) => setState(() => selected = f),
                );
              },
            ),
          ),
        ),
      );

      // Open popup menu and select Excluded
      await tester.tap(find.byType(AnalyticsTransactionFilterSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluded').last);
      await tester.pumpAndSettle();
      expect(selected, AnalyticsTransactionFilter.excludedOnly);

      // Open popup menu and select All
      await tester.tap(find.byType(AnalyticsTransactionFilterSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();
      expect(selected, AnalyticsTransactionFilter.all);

      // Open popup menu and select Included
      await tester.tap(find.byType(AnalyticsTransactionFilterSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Included').last);
      await tester.pumpAndSettle();
      expect(selected, AnalyticsTransactionFilter.includedOnly);
    });

    testWidgets('AnalyticsDateRangeSelector emits preset changes via popup menu', (tester) async {
      var selected = AnalyticsDateRange.currentMonth(DateTime(2025, 4, 10));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnalyticsDateRangeSelector(selectedRange: selected, onRangeChanged: (r) => selected = r),
          ),
        ),
      );

      await tester.tap(find.byType(AnalyticsDateRangeSelector));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Last Month'));
      await tester.pumpAndSettle();
      expect(selected.preset, AnalyticsDateRangePreset.lastMonth);
    });

    testWidgets('AnalyticsFilterBar renders both filter buttons in a row', (tester) async {
      var selectedRange = AnalyticsDateRange.currentMonth(DateTime(2025, 4, 10));
      var selectedFilter = AnalyticsTransactionFilter.includedOnly;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnalyticsFilterBar(
              selectedRange: selectedRange,
              onRangeChanged: (r) => selectedRange = r,
              selectedFilter: selectedFilter,
              onFilterChanged: (f) => selectedFilter = f,
            ),
          ),
        ),
      );

      expect(find.byType(AnalyticsDateRangeSelector), findsOneWidget);
      expect(find.byType(AnalyticsTransactionFilterSelector), findsOneWidget);
      expect(find.text('This Month'), findsOneWidget);
      expect(find.text('Included'), findsOneWidget);
    });
  });

  group('MonthlyTrendChart', () {
    testWidgets('renders empty state when points are empty or zero', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: MonthlyTrendChart(points: [])),
        ),
      );

      expect(find.text('Monthly Spending Trend'), findsOneWidget);
      expect(find.text('No monthly spending data for this period.'), findsOneWidget);
    });

    testWidgets('renders bars and partial month footnote', (tester) async {
      final points = [
        MonthlyTrendPoint(
          year: 2025,
          month: 3,
          rangeStart: DateTime(2025, 3, 1),
          rangeEndExclusive: DateTime(2025, 4, 1),
          totalAmount: 500,
          transactionCount: 3,
          isPartialMonth: false,
        ),
        MonthlyTrendPoint(
          year: 2025,
          month: 4,
          rangeStart: DateTime(2025, 4, 1),
          rangeEndExclusive: DateTime(2025, 4, 11),
          totalAmount: 200,
          transactionCount: 1,
          isPartialMonth: true,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: MonthlyTrendChart(points: points)),
          ),
        ),
      );

      expect(find.text('* Current month-to-date (partial month)'), findsOneWidget);
    });
  });

  group('CategoryBarChart & CategoryDonutChart', () {
    final sampleCategories = [
      const CategoryBreakdownItem(
        categoryId: 1,
        categoryName: 'Food',
        totalAmount: 300,
        percentageOfTotal: 60,
        transactionCount: 2,
        averageTransactionAmount: 150,
        minTransactionAmount: 100,
        maxTransactionAmount: 200,
        mostFrequentTitles: [],
      ),
      const CategoryBreakdownItem(
        categoryId: 2,
        categoryName: 'Transport',
        totalAmount: 200,
        percentageOfTotal: 40,
        transactionCount: 1,
        averageTransactionAmount: 200,
        minTransactionAmount: 200,
        maxTransactionAmount: 200,
        mostFrequentTitles: [],
      ),
    ];

    testWidgets('CategoryBarChart renders empty state and non-empty bars', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: CategoryBarChart(categories: [])),
        ),
      );
      expect(find.text('No category spending data for this period.'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CategoryBarChart(categories: sampleCategories)),
        ),
      );
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('₹300.00'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
    });

    testWidgets('CategoryDonutChart handles zero totals and renders legend', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CategoryDonutChart(
              categories: [
                CategoryBreakdownItem(
                  categoryId: 1,
                  categoryName: 'Zero',
                  totalAmount: 0,
                  percentageOfTotal: 0,
                  transactionCount: 1,
                  averageTransactionAmount: 0,
                  minTransactionAmount: 0,
                  maxTransactionAmount: 0,
                  mostFrequentTitles: [],
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('No category distribution data for this period.'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: CategoryDonutChart(categories: sampleCategories)),
          ),
        ),
      );
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('60.0%'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('40.0%'), findsOneWidget);
    });
  });
}
