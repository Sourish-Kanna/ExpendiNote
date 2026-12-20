import 'package:expend_note/models/analytics_models.dart';
import 'package:expend_note/widgets/analytics/category_bar_chart.dart';
import 'package:expend_note/widgets/analytics/category_donut_chart.dart';
import 'package:expend_note/widgets/analytics/monthly_trend_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Analytics Insights & Drilldowns Widget Tests', () {
    final sampleCategories = [
      CategoryBreakdownItem(
        categoryId: 1,
        categoryName: 'Groceries',
        totalAmount: 1500,
        percentageOfTotal: 60,
        transactionCount: 5,
        averageTransactionAmount: 300,
        minTransactionAmount: 100,
        maxTransactionAmount: 500,
        mostFrequentTitles: const [],
        categoryColor: Colors.green.toARGB32(),
      ),
      CategoryBreakdownItem(
        categoryId: 2,
        categoryName: 'Dining Out',
        totalAmount: 1000,
        percentageOfTotal: 40,
        transactionCount: 3,
        averageTransactionAmount: 333.33,
        minTransactionAmount: 200,
        maxTransactionAmount: 500,
        mostFrequentTitles: const [],
        categoryColor: Colors.orange.toARGB32(),
      ),
    ];

    final sampleMonthlyPoints = [
      MonthlyTrendPoint(
        year: 2025,
        month: 3,
        rangeStart: DateTime(2025, 3, 1),
        rangeEndExclusive: DateTime(2025, 4, 1),
        totalAmount: 2500,
        transactionCount: 8,
        previousMonthTotal: 2000,
        absoluteChange: 500,
        percentageChange: 25.0,
        isPartialMonth: false,
      ),
      MonthlyTrendPoint(
        year: 2025,
        month: 4,
        rangeStart: DateTime(2025, 4, 1),
        rangeEndExclusive: DateTime(2025, 5, 1),
        totalAmount: 2800,
        transactionCount: 9,
        previousMonthTotal: 2500,
        absoluteChange: 300,
        percentageChange: 12.0,
        isPartialMonth: true,
      ),
    ];

    testWidgets('CategoryBarChart invokes onCategoryTap when row tapped', (
      tester,
    ) async {
      CategoryBreakdownItem? tappedItem;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CategoryBarChart(
              categories: sampleCategories,
              onCategoryTap: (item) => tappedItem = item,
            ),
          ),
        ),
      );

      expect(find.text('Groceries'), findsOneWidget);
      await tester.tap(find.text('Groceries'));
      await tester.pump();

      expect(tappedItem, isNotNull);
      expect(tappedItem?.categoryName, equals('Groceries'));
    });

    testWidgets('CategoryDonutChart invokes onCategoryTap when legend tapped', (
      tester,
    ) async {
      CategoryBreakdownItem? tappedItem;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CategoryDonutChart(
              categories: sampleCategories,
              onCategoryTap: (item) => tappedItem = item,
            ),
          ),
        ),
      );

      expect(find.text('Dining Out'), findsOneWidget);
      await tester.tap(find.text('Dining Out'));
      await tester.pump();

      expect(tappedItem, isNotNull);
      expect(tappedItem?.categoryName, equals('Dining Out'));
    });

    testWidgets('MonthlyTrendChart renders points and supports tap callback', (
      tester,
    ) async {
      MonthlyTrendPoint? tappedPoint;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MonthlyTrendChart(
              points: sampleMonthlyPoints,
              onMonthTap: (pt) => tappedPoint = pt,
            ),
          ),
        ),
      );

      expect(find.text('Monthly Spending Trend'), findsOneWidget);
      expect(find.text('Mar'), findsOneWidget);
      expect(find.text('Apr*'), findsOneWidget);
      expect(tappedPoint, isNull);
    });
  });
}
