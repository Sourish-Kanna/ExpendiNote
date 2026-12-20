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
  group('Unified eligibility and filter modes', () {
    final baseDate = DateTime(2025, 3, 10, 12, 0);
    final transactions = [
      _tx(
        id: 1,
        title: 'Included Tx & Cat',
        amount: 100,
        date: baseDate,
        categoryId: 1,
        categoryName: 'Food',
        includeInSpendingAnalysis: true,
        categoryIncludeInSpendingAnalysis: true,
      ),
      _tx(
        id: 2,
        title: 'Excluded Tx, Included Cat',
        amount: 200,
        date: baseDate,
        categoryId: 1,
        categoryName: 'Food',
        includeInSpendingAnalysis: false,
        categoryIncludeInSpendingAnalysis: true,
      ),
      _tx(
        id: 3,
        title: 'Included Tx, Excluded Cat',
        amount: 300,
        date: baseDate,
        categoryId: 2,
        categoryName: 'Reimbursable',
        includeInSpendingAnalysis: true,
        categoryIncludeInSpendingAnalysis: false,
      ),
      _tx(
        id: 4,
        title: 'Excluded Tx & Cat',
        amount: 400,
        date: baseDate,
        categoryId: 2,
        categoryName: 'Reimbursable',
        includeInSpendingAnalysis: false,
        categoryIncludeInSpendingAnalysis: false,
      ),
      _tx(
        id: 5,
        title: 'Investment Excluded Cat',
        amount: 500,
        date: baseDate,
        categoryId: 3,
        categoryName: 'Investment',
        includeInSpendingAnalysis: true,
        categoryIncludeInSpendingAnalysis: false,
      ),
      _tx(
        id: 6,
        title: 'Investment Included Cat',
        amount: 600,
        date: baseDate,
        categoryId: 4,
        categoryName: 'Investment',
        includeInSpendingAnalysis: true,
        categoryIncludeInSpendingAnalysis: true,
      ),
      _tx(
        id: 7,
        title: 'Uncategorized Legacy Tx',
        amount: 700,
        date: baseDate,
        categoryId: null,
        categoryName: null,
        includeInSpendingAnalysis: true,
        categoryIncludeInSpendingAnalysis: null,
      ),
    ];

    test('includedOnly returns only tx=true AND category=true', () {
      final result = AnalyticsService.filterTransactions(
        transactions,
        filter: AnalyticsTransactionFilter.includedOnly,
      );
      expect(result.map((t) => t.id), equals([6, 1]));
    });

    test('excludedOnly is the exact complement of includedOnly', () {
      final result = AnalyticsService.filterTransactions(
        transactions,
        filter: AnalyticsTransactionFilter.excludedOnly,
      );
      expect(result.map((t) => t.id), equals([7, 5, 4, 3, 2]));
    });

    test('all returns every transaction ordered by date desc then id desc', () {
      final result = AnalyticsService.filterTransactions(
        transactions,
        filter: AnalyticsTransactionFilter.all,
      );
      expect(result.map((t) => t.id), equals([7, 6, 5, 4, 3, 2, 1]));
    });

    test(
      'Investment category follows identical rules to ordinary categories',
      () {
        final excludedInvest = _tx(
          id: 10,
          title: 'SIP',
          amount: 1000,
          date: baseDate,
          categoryId: 10,
          categoryName: 'Investment',
          includeInSpendingAnalysis: true,
          categoryIncludeInSpendingAnalysis: false,
        );
        final includedInvest = _tx(
          id: 11,
          title: 'ETF',
          amount: 500,
          date: baseDate,
          categoryId: 11,
          categoryName: 'Investment',
          includeInSpendingAnalysis: true,
          categoryIncludeInSpendingAnalysis: true,
        );

        expect(AnalyticsService.isIncludedTransaction(excludedInvest), isFalse);
        expect(AnalyticsService.isIncludedTransaction(includedInvest), isTrue);

        final categories = AnalyticsService.calculateCategoryBreakdown(
          transactions: [excludedInvest, includedInvest],
          filter: AnalyticsTransactionFilter.includedOnly,
        );
        expect(categories.length, 1);
        expect(categories.first.categoryName, 'Investment');
        expect(categories.first.totalAmount, 500);
      },
    );

    test('falls back to categoryEligibilityById map when metadata is null', () {
      final tx = _tx(
        id: 20,
        amount: 50,
        date: baseDate,
        categoryId: 99,
        includeInSpendingAnalysis: true,
        categoryIncludeInSpendingAnalysis: null,
      );

      expect(AnalyticsService.isIncludedTransaction(tx), isFalse);
      expect(
        AnalyticsService.isIncludedTransaction(
          tx,
          categoryEligibilityById: const {99: true},
        ),
        isTrue,
      );
      expect(
        AnalyticsService.isIncludedTransaction(
          tx,
          categoryEligibilityById: const {99: false},
        ),
        isFalse,
      );
    });
  });

  group('AnalyticsDateRange handling', () {
    test('currentMonth covers 1st through reference date inclusive and excludes future', () {
      final ref = DateTime(2025, 4, 15, 18, 30);
      final range = AnalyticsDateRange.currentMonth(ref);

      expect(range.start, DateTime(2025, 4, 1));
      expect(range.end, DateTime(2025, 4, 16));
      expect(range.dayCount, 15);
      expect(range.isMonthToDate, isTrue);

      expect(range.contains(DateTime(2025, 3, 31, 23, 59, 59)), isFalse);
      expect(range.contains(DateTime(2025, 4, 1, 0, 0, 0)), isTrue);
      expect(range.contains(DateTime(2025, 4, 15, 23, 59, 59)), isTrue);
      expect(range.contains(DateTime(2025, 4, 16, 0, 0, 0)), isFalse);
    });

    test('leap year February 2024 vs non-leap February 2025', () {
      final leap = AnalyticsDateRange.forMonth(2024, 2, DateTime(2024, 3, 10));
      expect(leap.start, DateTime(2024, 2, 1));
      expect(leap.end, DateTime(2024, 3, 1));
      expect(leap.dayCount, 29);
      expect(leap.isMonthToDate, isFalse);

      final nonLeap = AnalyticsDateRange.forMonth(
        2025,
        2,
        DateTime(2025, 3, 10),
      );
      expect(nonLeap.start, DateTime(2025, 2, 1));
      expect(nonLeap.end, DateTime(2025, 3, 1));
      expect(nonLeap.dayCount, 28);
      expect(nonLeap.isMonthToDate, isFalse);
    });

    test('forMonth returns empty range for future month', () {
      final range = AnalyticsDateRange.forMonth(2025, 6, DateTime(2025, 4, 15));
      expect(range.dayCount, 0);
      expect(range.contains(DateTime(2025, 6, 1)), isFalse);
    });

    test('lastMonth handles January rollover to December of previous year', () {
      final range = AnalyticsDateRange.lastMonth(DateTime(2025, 1, 10));
      expect(range.start, DateTime(2024, 12, 1));
      expect(range.end, DateTime(2025, 1, 1));
      expect(range.dayCount, 31);
      expect(range.isMonthToDate, isFalse);
    });
  });

  group('Overall analytics metrics', () {
    test('returns zeroes and nulls for empty data', () {
      final range = AnalyticsDateRange.forMonth(2025, 3, DateTime(2025, 4, 5));
      final metrics = AnalyticsService.calculateOverviewMetrics(
        transactions: const [],
        range: range,
      );

      expect(metrics.totalAmount, 0.0);
      expect(metrics.transactionCount, 0);
      expect(metrics.averageTransactionAmount, 0.0);
      expect(metrics.minTransactionAmount, 0.0);
      expect(metrics.maxTransactionAmount, 0.0);
      expect(metrics.totalDays, 31);
      expect(metrics.daysWithTransactions, 0);
      expect(metrics.daysWithoutTransactions, 31);
      expect(metrics.highestSpendingDay, isNull);
      expect(metrics.averagePerMonth, isNull);
    });

    test(
      'calculates single transaction and omits averagePerMonth on partial MTD',
      () {
        final ref = DateTime(2025, 4, 10);
        final range = AnalyticsDateRange.currentMonth(ref);
        final txs = [_tx(id: 1, amount: 250, date: DateTime(2025, 4, 5))];
        final metrics = AnalyticsService.calculateOverviewMetrics(
          transactions: txs,
          range: range,
        );

        expect(metrics.totalAmount, 250.0);
        expect(metrics.transactionCount, 1);
        expect(metrics.averageTransactionAmount, 250.0);
        expect(metrics.minTransactionAmount, 250.0);
        expect(metrics.maxTransactionAmount, 250.0);
        expect(metrics.totalDays, 10);
        expect(metrics.daysWithTransactions, 1);
        expect(metrics.daysWithoutTransactions, 9);
        expect(metrics.averagePerDay, 25.0);
        expect(metrics.averagePerWeek, 175.0);
        expect(metrics.averagePerMonth, isNull);
        expect(metrics.isMonthToDate, isTrue);
        expect(metrics.highestSpendingDay?.date, DateTime(2025, 4, 5));
      },
    );

    test('breaks highest spending day ties in favor of latest date', () {
      final range = AnalyticsDateRange.custom(
        startInclusive: DateTime(2025, 3, 1),
        endInclusive: DateTime(2025, 3, 5),
      );
      final txs = [
        _tx(id: 1, amount: 100, date: DateTime(2025, 3, 2)),
        _tx(id: 2, amount: 100, date: DateTime(2025, 3, 4)),
      ];
      final metrics = AnalyticsService.calculateOverviewMetrics(
        transactions: txs,
        range: range,
      );
      expect(metrics.highestSpendingDay?.date, DateTime(2025, 3, 4));
      expect(metrics.averagePerMonth, isNull);
    });
  });

  group('Category breakdown', () {
    test('computes percentages, stats, sorting, ties, and frequent titles', () {
      final range = AnalyticsDateRange.forMonth(2025, 3, DateTime(2025, 4, 1));
      final txs = [
        _tx(
          id: 1,
          title: 'Coffee',
          amount: 50,
          date: DateTime(2025, 3, 1),
          categoryId: 1,
          categoryName: 'Food',
        ),
        _tx(
          id: 2,
          title: 'coffee ',
          amount: 150,
          date: DateTime(2025, 3, 2),
          categoryId: 1,
          categoryName: 'Food',
        ),
        _tx(
          id: 3,
          title: 'Lunch',
          amount: 100,
          date: DateTime(2025, 3, 3),
          categoryId: 1,
          categoryName: 'Food',
        ),
        _tx(
          id: 4,
          title: 'Bus',
          amount: 300,
          date: DateTime(2025, 3, 4),
          categoryId: 2,
          categoryName: 'Transport',
        ),
        _tx(
          id: 5,
          title: 'Excluded Item',
          amount: 999,
          date: DateTime(2025, 3, 5),
          categoryId: 3,
          categoryName: 'Bills',
          includeInSpendingAnalysis: false,
        ),
      ];

      final breakdown = AnalyticsService.calculateCategoryBreakdown(
        transactions: txs,
        range: range,
        filter: AnalyticsTransactionFilter.includedOnly,
      );

      expect(breakdown.length, 2);
      // Tie on totalAmount (300 vs 300) breaks alphabetically: Food before Transport
      expect(breakdown[0].categoryName, 'Food');
      expect(breakdown[0].percentageOfTotal, closeTo(50.0, 0.001));
      expect(breakdown[0].transactionCount, 3);
      expect(breakdown[0].minTransactionAmount, 50.0);
      expect(breakdown[0].maxTransactionAmount, 150.0);
      expect(breakdown[0].averageTransactionAmount, 100.0);
      expect(breakdown[0].largestTransaction?.id, 2);
      // Filtered transactions are sorted descending by date/id, so Mar 2 ('coffee') wins display casing
      expect(breakdown[0].mostFrequentTitles.first.title, 'coffee');
      expect(breakdown[0].mostFrequentTitles.first.count, 2);
      expect(breakdown[1].categoryName, 'Transport');
    });
  });

  group('Monthly trends', () {
    test(
      'compares completed months only and never compares partial current month',
      () {
        final ref = DateTime(2025, 4, 15);
        final range = AnalyticsDateRange.lastNMonths(3, ref);
        final txs = [
          _tx(id: 1, amount: 200, date: DateTime(2025, 2, 10)),
          _tx(id: 2, amount: 300, date: DateTime(2025, 3, 12)),
          _tx(id: 3, amount: 50, date: DateTime(2025, 4, 10)),
          // Future transaction inside April should be excluded by range.end
          _tx(id: 4, amount: 900, date: DateTime(2025, 4, 20)),
        ];

        final trends = AnalyticsService.calculateMonthlyTrends(
          transactions: txs,
          range: range,
          referenceDate: ref,
        );

        expect(trends.length, 3);

        expect(trends[0].month, 2);
        expect(trends[0].isPartialMonth, isFalse);
        expect(trends[0].totalAmount, 200.0);
        expect(trends[0].hasValidComparison, isFalse);

        expect(trends[1].month, 3);
        expect(trends[1].isPartialMonth, isFalse);
        expect(trends[1].totalAmount, 300.0);
        expect(trends[1].previousMonthTotal, 200.0);
        expect(trends[1].absoluteChange, 100.0);
        expect(trends[1].percentageChange, closeTo(50.0, 0.001));
        expect(trends[1].hasValidComparison, isTrue);

        expect(trends[2].month, 4);
        expect(trends[2].isPartialMonth, isTrue);
        expect(trends[2].totalAmount, 50.0);
        expect(trends[2].absoluteChange, isNull);
        expect(trends[2].percentageChange, isNull);
        expect(trends[2].hasValidComparison, isFalse);
      },
    );

    test(
      'sets percentageChange to null when previous completed month was zero',
      () {
        final ref = DateTime(2025, 4, 15);
        final range = AnalyticsDateRange.lastNMonths(3, ref);
        final txs = [_tx(id: 1, amount: 150, date: DateTime(2025, 3, 12))];

        final trends = AnalyticsService.calculateMonthlyTrends(
          transactions: txs,
          range: range,
          referenceDate: ref,
        );

        expect(trends[1].previousMonthTotal, 0.0);
        expect(trends[1].absoluteChange, 150.0);
        expect(trends[1].percentageChange, isNull);
      },
    );
  });

  group('Daily and weekday/weekend analytics', () {
    test('fills zero days and splits Mon-Fri vs Sat-Sun accurately', () {
      // 2025-03-03 (Mon) through 2025-03-09 (Sun) = 5 weekdays, 2 weekend days
      final range = AnalyticsDateRange.custom(
        startInclusive: DateTime(2025, 3, 3),
        endInclusive: DateTime(2025, 3, 9),
      );
      final txs = [
        _tx(id: 1, amount: 100, date: DateTime(2025, 3, 3)), // Mon
        _tx(id: 2, amount: 150, date: DateTime(2025, 3, 5)), // Wed
        _tx(id: 3, amount: 250, date: DateTime(2025, 3, 8)), // Sat
      ];

      final daily = AnalyticsService.calculateDailySpending(
        transactions: txs,
        range: range,
      );
      expect(daily.length, 7);
      expect(daily[0].totalAmount, 100);
      expect(daily[1].totalAmount, 0);
      expect(daily[5].totalAmount, 250);

      final ww = AnalyticsService.calculateWeekdayWeekendComparison(
        transactions: txs,
        range: range,
      );
      expect(ww.weekdayDayCount, 5);
      expect(ww.weekendDayCount, 2);
      expect(ww.weekdayTotal, 250);
      expect(ww.weekendTotal, 250);
      expect(ww.weekdayActiveDayCount, 2);
      expect(ww.weekendActiveDayCount, 1);
      expect(ww.weekdayAveragePerDay, 50.0);
      expect(ww.weekendAveragePerDay, 125.0);
      expect(ww.weekdayPercentage, closeTo(50.0, 0.001));
      expect(ww.weekendPercentage, closeTo(50.0, 0.001));
    });
  });

  group('Small expense analyzer', () {
    test(
      'respects inclusive threshold boundary and throws on negative threshold',
      () {
        final txs = [
          _tx(id: 1, title: 'Tea', amount: 100, date: DateTime(2025, 3, 1)),
          _tx(id: 2, title: 'Tea', amount: 50, date: DateTime(2025, 3, 2)),
          _tx(
            id: 3,
            title: 'Dinner',
            amount: 100.01,
            date: DateTime(2025, 3, 3),
          ),
        ];

        final summary = AnalyticsService.calculateSmallExpenseSummary(
          transactions: txs,
          threshold: 100.0,
        );

        expect(summary.qualifyingTransactionCount, 2);
        expect(summary.qualifyingTotalAmount, 150.0);
        expect(summary.averageQualifyingAmount, 75.0);
        expect(
          summary.percentageOfTotalSpending,
          closeTo((150.0 / 250.01) * 100.0, 0.001),
        );
        expect(summary.frequentTitles.first.title, 'Tea');
        expect(summary.frequentTitles.first.count, 2);
        expect(summary.categoryBreakdown.length, 1);

        expect(
          () => AnalyticsService.calculateSmallExpenseSummary(
            transactions: txs,
            threshold: -1,
          ),
          throwsArgumentError,
        );
      },
    );
  });

  group('Automatic insights', () {
    test('returns empty list when data is insufficient', () {
      final range = AnalyticsDateRange.currentMonth(DateTime(2025, 4, 10));
      final overview = AnalyticsService.calculateOverviewMetrics(
        transactions: const [],
        range: range,
      );
      final insights = AnalyticsService.generateInsights(
        overview: overview,
        categoryBreakdown: const [],
        monthlyTrends: const [],
        weekdayWeekend: AnalyticsService.calculateWeekdayWeekendComparison(
          transactions: const [],
          range: range,
        ),
        filter: AnalyticsTransactionFilter.includedOnly,
      );
      expect(insights, isEmpty);
    });

    test(
      'omits month-over-month insight when only a partial month is present',
      () {
        final ref = DateTime(2025, 4, 10);
        final range = AnalyticsDateRange.currentMonth(ref);
        final txs = [
          _tx(id: 1, title: 'Tea', amount: 50, date: DateTime(2025, 4, 2)),
          _tx(id: 2, title: 'Lunch', amount: 250, date: DateTime(2025, 4, 5)),
        ];

        final insights = AnalyticsService.generateInsights(
          overview: AnalyticsService.calculateOverviewMetrics(
            transactions: txs,
            range: range,
          ),
          categoryBreakdown: AnalyticsService.calculateCategoryBreakdown(
            transactions: txs,
            range: range,
          ),
          monthlyTrends: AnalyticsService.calculateMonthlyTrends(
            transactions: txs,
            range: range,
            referenceDate: ref,
          ),
          weekdayWeekend: AnalyticsService.calculateWeekdayWeekendComparison(
            transactions: txs,
            range: range,
          ),
          smallExpenses: AnalyticsService.calculateSmallExpenseSummary(
            transactions: txs,
            threshold: 100,
            range: range,
          ),
          filter: AnalyticsTransactionFilter.includedOnly,
        );

        expect(
          insights.any(
            (i) => i.type == AnalyticsInsightType.monthOverMonthChange,
          ),
          isFalse,
        );
        expect(
          insights.every(
            (i) => i.filter == AnalyticsTransactionFilter.includedOnly,
          ),
          isTrue,
        );
        expect(insights.length, inInclusiveRange(3, 5));
      },
    );
  });
}
