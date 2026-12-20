import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/models/weekly_report.dart';
import 'package:expend_note/services/notification_service.dart';
import 'package:expend_note/services/weekly_spending_calculator.dart';
import 'package:expend_note/utils/weekly_date_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WeeklyDateUtils Tests', () {
    test('getWeekStart returns Sunday 00:00:00 for any given day of week', () {
      // Wednesday Oct 15, 2025 -> Sunday Oct 12, 2025
      final wednesday = DateTime(2025, 10, 15, 14, 30);
      expect(
        WeeklyDateUtils.getWeekStart(wednesday),
        DateTime(2025, 10, 12, 0, 0, 0),
      );

      // Sunday Oct 12, 2025 -> Sunday Oct 12, 2025
      final sundayInput = DateTime(2025, 10, 12, 8, 0);
      expect(
        WeeklyDateUtils.getWeekStart(sundayInput),
        DateTime(2025, 10, 12, 0, 0, 0),
      );

      // Saturday Oct 18, 2025 (immediately before Sunday boundary) -> Sunday Oct 12, 2025
      final saturdayInput = DateTime(2025, 10, 18, 23, 59, 59);
      expect(
        WeeklyDateUtils.getWeekStart(saturdayInput),
        DateTime(2025, 10, 12, 0, 0, 0),
      );

      // Sunday Oct 19, 2025 (immediately after Saturday boundary) -> Sunday Oct 19, 2025
      final nextSundayInput = DateTime(2025, 10, 19, 0, 0, 0);
      expect(
        WeeklyDateUtils.getWeekStart(nextSundayInput),
        DateTime(2025, 10, 19, 0, 0, 0),
      );
    });

    test('getLatestCompletedWeekRange excludes current incomplete week', () {
      // Reference date: Wednesday Oct 15, 2025
      // Current week is Sun Oct 12 - Sat Oct 18 (incomplete)
      // Latest completed week: Sun Oct 5 to Sun Oct 12 (exclusive end)
      final ref = DateTime(2025, 10, 15, 10, 0);
      final range = WeeklyDateUtils.getLatestCompletedWeekRange(ref);

      expect(range.start, DateTime(2025, 10, 5, 0, 0, 0));
      expect(range.end, DateTime(2025, 10, 12, 0, 0, 0));
    });

    test(
      'getLatestCompletedWeekRange on Sunday returns the week that just ended',
      () {
        // Reference date: Sunday Oct 12, 2025 at 10:00 AM
        // Latest completed week: Sun Oct 5 to Sun Oct 12 (exclusive end)
        final sundayRef = DateTime(2025, 10, 12, 10, 0);
        final range = WeeklyDateUtils.getLatestCompletedWeekRange(sundayRef);

        expect(range.start, DateTime(2025, 10, 5, 0, 0, 0));
        expect(range.end, DateTime(2025, 10, 12, 0, 0, 0));
      },
    );

    test('getPreviousCompletedWeekRange returns week immediately preceding latest completed week', () {
      final ref = DateTime(2025, 10, 15, 10, 0);
      final range = WeeklyDateUtils.getPreviousCompletedWeekRange(ref);

      expect(range.start, DateTime(2025, 9, 28, 0, 0, 0));
      expect(range.end, DateTime(2025, 10, 5, 0, 0, 0));
    });

    test('getTwelveCompletedWeeksRanges returns 12 consecutive weeks in chronological order', () {
      final ref = DateTime(2025, 10, 15, 10, 0);
      final ranges = WeeklyDateUtils.getTwelveCompletedWeeksRanges(ref);

      expect(ranges.length, 12);
      expect(ranges.last.start, DateTime(2025, 10, 5, 0, 0, 0));
      expect(ranges.last.end, DateTime(2025, 10, 12, 0, 0, 0));

      // First week should be 11 weeks before latest completed week
      expect(ranges.first.start, DateTime(2025, 7, 20, 0, 0, 0));
      expect(ranges.first.end, DateTime(2025, 7, 27, 0, 0, 0));

      // Verify strict continuity
      for (var i = 0; i < ranges.length - 1; i++) {
        expect(ranges[i].end, ranges[i + 1].start);
      }
    });

    test('Handles month and year boundaries correctly', () {
      // Reference date: Jan 5, 2026 (Monday)
      // Latest completed week: Sun Dec 28, 2025 to Sun Jan 4, 2026
      final ref = DateTime(2026, 1, 5, 10, 0);
      final range = WeeklyDateUtils.getLatestCompletedWeekRange(ref);

      expect(range.start, DateTime(2025, 12, 28, 0, 0, 0));
      expect(range.end, DateTime(2026, 1, 4, 0, 0, 0));
    });
  });

  group('WeeklySpendingCalculator Engine Tests', () {
    final refDate = DateTime(2025, 10, 15, 12, 0); // Wed Oct 15
    // Latest week: Oct 5 (Sun) -> Oct 12 (Sun 00:00)
    // Previous week: Sep 28 (Sun) -> Oct 5 (Sun 00:00)

    test('Scenario 1: Multiple transactions on the same day (Sunday)', () {
      final txs = [
        Transaction(
          id: 1,
          title: 'Lunch',
          amount: 25.0,
          date: DateTime(2025, 10, 5, 12, 0), // Sun
          categoryId: 1,
          categoryName: 'Food',
        ),
        Transaction(
          id: 2,
          title: 'Dinner',
          amount: 45.0,
          date: DateTime(2025, 10, 5, 19, 0), // Sun
          categoryId: 1,
          categoryName: 'Food',
        ),
      ];

      final report = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txs,
      );

      expect(report.latestWeekTotal, 70.0);
      expect(report.latestWeekTransactionCount, 2);
      expect(report.dailySpending[0].total, 70.0); // Sunday
      expect(report.dailySpending[0].date.weekday, DateTime.sunday);
      expect(report.dailySpending[6].date.weekday, DateTime.saturday);
      expect(report.dailySpending[0].transactionCount, 2);
    });

    test(
      'Scenario 2 & 3: Days with no transactions & an entirely empty week',
      () {
        final report = WeeklySpendingCalculator.generateReport(
          referenceDate: refDate,
          eligibleTransactions: [],
        );

        expect(report.latestWeekTotal, 0.0);
        expect(report.previousWeekTotal, 0.0);
        expect(report.latestWeekTransactionCount, 0);
        expect(report.dailySpending.length, 7);
        for (final day in report.dailySpending) {
          expect(day.total, 0.0);
          expect(day.transactionCount, 0);
        }
        expect(report.direction, SpendingDirection.unchanged);
        expect(report.percentageDifference, 0.0);
      },
    );

    test('Scenario 4: Previous week zero spending, latest week > 0 (started from zero)', () {
      final txs = [
        Transaction(
          id: 1,
          title: 'Groceries',
          amount: 100.0,
          date: DateTime(2025, 10, 7, 10, 0), // Tue in latest week
          categoryId: 1,
          categoryName: 'Food',
        ),
      ];

      final report = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txs,
      );

      expect(report.previousWeekTotal, 0.0);
      expect(report.latestWeekTotal, 100.0);
      expect(report.direction, SpendingDirection.startedFromZero);
      expect(report.percentageDifference, isNull);

      final content = NotificationService.formatWeeklyNotificationContent(
        report,
      );
      expect(content.body, 'You spent ₹100.00 last week.');
    });

    test('Scenario 5: Latest week zero spending, previous week > 0 (decreased 100%)', () {
      final txs = [
        Transaction(
          id: 1,
          title: 'Shoes',
          amount: 80.0,
          date: DateTime(
            2025,
            10,
            1,
            10,
            0,
          ), // Wed in previous week (Sep 29 - Oct 6)
          categoryId: 2,
          categoryName: 'Shopping',
        ),
      ];

      final report = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txs,
      );

      expect(report.previousWeekTotal, 80.0);
      expect(report.latestWeekTotal, 0.0);
      expect(report.direction, SpendingDirection.decreased);
      expect(report.percentageDifference, -100.0);

      final content = NotificationService.formatWeeklyNotificationContent(
        report,
      );
      expect(content.body, 'No eligible spending recorded for last week.');
    });

    test('Scenario 6: Spending increasing and decreasing between weeks', () {
      // Case A: Increased (100 -> 150, +50%)
      final txsIncrease = [
        Transaction(
          id: 1,
          title: 'Prev',
          amount: 100.0,
          date: DateTime(2025, 10, 1, 10, 0),
          categoryId: 1,
          categoryName: 'Food',
        ),
        Transaction(
          id: 2,
          title: 'Latest',
          amount: 150.0,
          date: DateTime(2025, 10, 8, 10, 0),
          categoryId: 1,
          categoryName: 'Food',
        ),
      ];

      final reportIncrease = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txsIncrease,
      );

      expect(reportIncrease.direction, SpendingDirection.increased);
      expect(reportIncrease.absoluteDifference, 50.0);
      expect(reportIncrease.percentageDifference, 50.0);

      final contentInc = NotificationService.formatWeeklyNotificationContent(
        reportIncrease,
      );
      expect(
        contentInc.body,
        'You spent ₹150.00 last week, up 50% from ₹100.00.',
      );

      // Case B: Decreased (200 -> 100, -50%)
      final txsDecrease = [
        Transaction(
          id: 1,
          title: 'Prev',
          amount: 200.0,
          date: DateTime(2025, 10, 1, 10, 0),
          categoryId: 1,
          categoryName: 'Food',
        ),
        Transaction(
          id: 2,
          title: 'Latest',
          amount: 100.0,
          date: DateTime(2025, 10, 8, 10, 0),
          categoryId: 1,
          categoryName: 'Food',
        ),
      ];

      final reportDecrease = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txsDecrease,
      );

      expect(reportDecrease.direction, SpendingDirection.decreased);
      expect(reportDecrease.absoluteDifference, -100.0);
      expect(reportDecrease.percentageDifference, -50.0);

      final contentDec = NotificationService.formatWeeklyNotificationContent(
        reportDecrease,
      );
      expect(
        contentDec.body,
        'You spent ₹100.00 last week, down 50% from ₹200.00.',
      );
    });

    test('Scenario 8: Top 3 category breakdown & category comparisons', () {
      final txs = [
        Transaction(
          id: 1,
          title: 'F1',
          amount: 300.0,
          date: DateTime(2025, 10, 7),
          categoryId: 1,
          categoryName: 'Food',
        ),
        Transaction(
          id: 2,
          title: 'S1',
          amount: 200.0,
          date: DateTime(2025, 10, 7),
          categoryId: 2,
          categoryName: 'Shopping',
        ),
        Transaction(
          id: 3,
          title: 'T1',
          amount: 100.0,
          date: DateTime(2025, 10, 7),
          categoryId: 3,
          categoryName: 'Transport',
        ),
        Transaction(
          id: 4,
          title: 'B1',
          amount: 50.0,
          date: DateTime(2025, 10, 7),
          categoryId: 4,
          categoryName: 'Bills',
        ),
      ];

      final report = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txs,
      );

      expect(report.topCategories.length, 3);
      expect(report.topCategories[0].categoryName, 'Food');
      expect(report.topCategories[0].total, 300.0);
      expect(report.topCategories[1].categoryName, 'Shopping');
      expect(report.topCategories[1].total, 200.0);
      expect(report.topCategories[2].categoryName, 'Transport');
      expect(report.topCategories[2].total, 100.0);
    });

    test('Scenario 12: Twelve consecutive completed weeks, including zero-spending weeks', () {
      // Provide single transaction in week 1 (oldest) and single in week 12 (latest)
      final ranges = WeeklyDateUtils.getTwelveCompletedWeeksRanges(refDate);
      final txs = [
        Transaction(
          id: 1,
          title: 'Oldest',
          amount: 50.0,
          date: ranges.first.start.add(const Duration(hours: 2)),
          categoryId: 1,
          categoryName: 'Food',
        ),
        Transaction(
          id: 2,
          title: 'Latest',
          amount: 120.0,
          date: ranges.last.start.add(const Duration(hours: 2)),
          categoryId: 1,
          categoryName: 'Food',
        ),
      ];

      final report = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txs,
      );

      expect(report.twelveWeekTrend.length, 12);
      expect(report.twelveWeekTrend.first.totalSpending, 50.0);
      expect(report.twelveWeekTrend.last.totalSpending, 120.0);
      expect(
        report.twelveWeekTrend[1].totalSpending,
        0.0,
      ); // Zero spending week included
    });

    test('Scenario 13: Current incomplete week is excluded', () {
      final txs = [
        Transaction(
          id: 1,
          title: 'Today spending (Current Week)',
          amount: 500.0,
          date: DateTime(
            2025,
            10,
            15,
            11,
            0,
          ), // Wed Oct 15 (current incomplete week)
          categoryId: 1,
          categoryName: 'Food',
        ),
        Transaction(
          id: 2,
          title: 'Latest completed week spending',
          amount: 40.0,
          date: DateTime(
            2025,
            10,
            10,
            11,
            0,
          ), // Fri Oct 10 (latest completed week)
          categoryId: 1,
          categoryName: 'Food',
        ),
      ];

      final report = WeeklySpendingCalculator.generateReport(
        referenceDate: refDate,
        eligibleTransactions: txs,
      );

      expect(report.latestWeekTotal, 40.0);
      expect(report.latestWeekTransactionCount, 1);
    });
  });
}
