import 'package:expend_note/models/analytics_models.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/services/analytics_service.dart';
import 'package:flutter_test/flutter_test.dart';

Transaction _tx({
  int? id,
  String title = 'Expense',
  required double amount,
  required DateTime date,
  int? categoryId = 1,
  String? categoryName = 'Food',
  bool includeInSpendingAnalysis = true,
  bool? categoryIncludeInSpendingAnalysis = true,
}) {
  return Transaction(
    id: id,
    title: title,
    amount: amount,
    date: date,
    categoryId: categoryId,
    categoryName: categoryName,
    includeInSpendingAnalysis: includeInSpendingAnalysis,
    categoryIncludeInSpendingAnalysis: categoryIncludeInSpendingAnalysis,
  );
}

void main() {
  group('Weekly Analytics Integration', () {
    test(
      'uses Sunday-to-Saturday week boundaries matching WeeklyDateUtils',
      () {
        // Wednesday 2025-03-12 -> Sun 2025-03-09 to Sun 2025-03-16 (exclusive)
        final range = AnalyticsDateRange.forWeekContaining(
          DateTime(2025, 3, 12),
        );
        expect(range.start, DateTime(2025, 3, 9));
        expect(range.end, DateTime(2025, 3, 16));
        expect(range.dayCount, 7);

        expect(range.contains(DateTime(2025, 3, 8, 23, 59, 59)), isFalse);
        expect(range.contains(DateTime(2025, 3, 9, 0, 0, 0)), isTrue);
        expect(range.contains(DateTime(2025, 3, 15, 23, 59, 59)), isTrue);
        expect(range.contains(DateTime(2025, 3, 16, 0, 0, 0)), isFalse);
      },
    );

    test('handles empty week cleanly', () {
      final range = AnalyticsDateRange.forWeekContaining(DateTime(2025, 3, 12));
      final summary = AnalyticsService.calculateWeeklySummary(
        transactions: const [],
        weekRange: range,
      );

      expect(summary.overview.totalAmount, 0.0);
      expect(summary.overview.transactionCount, 0);
      expect(summary.overview.averageTransactionAmount, 0.0);
      expect(summary.overview.averagePerDay, 0.0);
      expect(summary.overview.daysWithTransactions, 0);
      expect(summary.overview.highestSpendingDay, isNull);
      expect(summary.lowestSpendingDay, isNull);
      expect(summary.dailySpending.length, 7);
      expect(summary.categoryBreakdown, isEmpty);
      expect(summary.previousWeekTotal, 0.0);
      expect(summary.absoluteChange, 0.0);
      expect(summary.percentageChange, 0.0);
    });

    test('computes weekly totals, boundaries, categories, weekday/weekend, and previous-week delta', () {
      // Target week: Sun 2025-03-09 .. Sat 2025-03-15
      final weekRange = AnalyticsDateRange.forWeekContaining(
        DateTime(2025, 3, 12),
      );
      final txs = [
        // Previous week (Sun 2025-03-02 .. Sat 2025-03-08)
        _tx(id: 1, title: 'Prev Week', amount: 200, date: DateTime(2025, 3, 4)),
        // First day of week (Sunday 2025-03-09)
        _tx(
          id: 2,
          title: 'Sunday Brunch',
          amount: 100,
          date: DateTime(2025, 3, 9, 0, 0),
          categoryId: 1,
          categoryName: 'Food',
        ),
        // Weekday (Tuesday 2025-03-11)
        _tx(
          id: 3,
          title: 'Train',
          amount: 150,
          date: DateTime(2025, 3, 11, 9, 0),
          categoryId: 2,
          categoryName: 'Transport',
        ),
        // Last day of week (Saturday 2025-03-15 23:59:59)
        _tx(
          id: 4,
          title: 'Dinner',
          amount: 50,
          date: DateTime(2025, 3, 15, 23, 59, 59),
          categoryId: 1,
          categoryName: 'Food',
        ),
        // Next week boundary (excluded)
        _tx(
          id: 5,
          title: 'Next Sun',
          amount: 999,
          date: DateTime(2025, 3, 16, 0, 0),
        ),
      ];

      final summary = AnalyticsService.calculateWeeklySummary(
        transactions: txs,
        weekRange: weekRange,
        filter: AnalyticsTransactionFilter.includedOnly,
      );

      expect(summary.overview.totalAmount, 300.0);
      expect(summary.overview.transactionCount, 3);
      expect(summary.overview.averageTransactionAmount, 100.0);
      expect(summary.overview.averagePerDay, closeTo(300.0 / 7.0, 0.001));
      expect(summary.overview.daysWithTransactions, 3);
      expect(summary.overview.highestSpendingDay?.date, DateTime(2025, 3, 11));
      expect(summary.lowestSpendingDay?.date, DateTime(2025, 3, 15));

      expect(summary.categoryBreakdown.length, 2);
      expect(summary.categoryBreakdown[0].categoryName, 'Food');
      expect(summary.categoryBreakdown[0].totalAmount, 150.0);
      expect(
        summary.categoryBreakdown[0].percentageOfTotal,
        closeTo(50.0, 0.001),
      );
      expect(summary.categoryBreakdown[1].categoryName, 'Transport');
      expect(summary.categoryBreakdown[1].totalAmount, 150.0);

      expect(summary.weekdayWeekend.weekdayTotal, 150.0);
      expect(summary.weekdayWeekend.weekendTotal, 150.0);
      expect(summary.weekdayWeekend.weekdayDayCount, 5);
      expect(summary.weekdayWeekend.weekendDayCount, 2);

      expect(summary.previousWeekTotal, 200.0);
      expect(summary.previousWeekTransactionCount, 1);
      expect(summary.absoluteChange, 100.0);
      expect(summary.percentageChange, closeTo(50.0, 0.001));
    });

    test('applies all three filter modes and treats Investment as ordinary category', () {
      final weekRange = AnalyticsDateRange.forWeekContaining(
        DateTime(2025, 3, 12),
      );
      final txs = [
        _tx(
          id: 1,
          title: 'Groceries',
          amount: 100,
          date: DateTime(2025, 3, 10),
          categoryId: 1,
          categoryName: 'Food',
          includeInSpendingAnalysis: true,
          categoryIncludeInSpendingAnalysis: true,
        ),
        _tx(
          id: 2,
          title: 'Reimbursed',
          amount: 200,
          date: DateTime(2025, 3, 11),
          categoryId: 1,
          categoryName: 'Food',
          includeInSpendingAnalysis: false,
          categoryIncludeInSpendingAnalysis: true,
        ),
        _tx(
          id: 3,
          title: 'Mutual Fund',
          amount: 500,
          date: DateTime(2025, 3, 12),
          categoryId: 3,
          categoryName: 'Investment',
          includeInSpendingAnalysis: true,
          categoryIncludeInSpendingAnalysis: false,
        ),
      ];

      final included = AnalyticsService.calculateWeeklySummary(
        transactions: txs,
        weekRange: weekRange,
        filter: AnalyticsTransactionFilter.includedOnly,
      );
      final excluded = AnalyticsService.calculateWeeklySummary(
        transactions: txs,
        weekRange: weekRange,
        filter: AnalyticsTransactionFilter.excludedOnly,
      );
      final all = AnalyticsService.calculateWeeklySummary(
        transactions: txs,
        weekRange: weekRange,
        filter: AnalyticsTransactionFilter.all,
      );

      expect(included.overview.totalAmount, 100.0);
      expect(excluded.overview.totalAmount, 700.0);
      expect(all.overview.totalAmount, 800.0);
      expect(
        excluded.categoryBreakdown.any((c) => c.categoryName == 'Investment'),
        isTrue,
      );
    });

    test('handles weeks spanning month and year boundaries', () {
      // Wed 2024-12-31 -> Sun 2024-12-29 .. Sat 2025-01-04
      final range = AnalyticsDateRange.forWeekContaining(
        DateTime(2024, 12, 31),
      );
      expect(range.start, DateTime(2024, 12, 29));
      expect(range.end, DateTime(2025, 1, 5));
      expect(range.dayCount, 7);

      final summary = AnalyticsService.calculateWeeklySummary(
        transactions: [
          _tx(id: 1, amount: 120, date: DateTime(2024, 12, 31)),
          _tx(id: 2, amount: 80, date: DateTime(2025, 1, 2)),
        ],
        weekRange: range,
      );
      expect(summary.overview.totalAmount, 200.0);
      expect(summary.overview.transactionCount, 2);
      expect(summary.overview.daysWithTransactions, 2);
      expect(summary.previousWeekRange.start, DateTime(2024, 12, 22));
      expect(summary.previousWeekRange.end, DateTime(2024, 12, 29));
    });
  });
}
