import '../models/analytics_models.dart';
import '../models/transaction.dart';
import '../models/weekly_report.dart';
import '../repositories/transaction_repository.dart';
import '../utils/weekly_date_utils.dart';

/// Calculation engine for weekly spending reports.
class WeeklySpendingCalculator {
  /// Calculates the complete [WeeklyReport] relative to [referenceDate] (defaults to DateTime.now()).
  ///
  /// Queries the database for transactions across the 12 completed weeks window
  /// using the unified [AnalyticsTransactionFilter] (defaults to [AnalyticsTransactionFilter.includedOnly]).
  static Future<WeeklyReport> calculateWeeklyReport([
    DateTime? referenceDate,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
  ]) async {
    final ref = referenceDate ?? DateTime.now();

    final twelveWeeksRanges = WeeklyDateUtils.getTwelveCompletedWeeksRanges(
      ref,
    );
    final overallStart = twelveWeeksRanges.first.start;
    final overallEnd = twelveWeeksRanges.last.end;

    final transactions = await TransactionRepository.getTransactionsInDateRange(
      startDate: overallStart,
      endDate: overallEnd,
      filter: filter,
    );

    return generateReport(
      referenceDate: ref,
      eligibleTransactions: transactions,
    );
  }

  /// Pure function to generate a [WeeklyReport] given a [referenceDate] and a list of
  /// pre-filtered eligible transactions.
  static WeeklyReport generateReport({
    required DateTime referenceDate,
    required List<Transaction> eligibleTransactions,
  }) {
    final latestRange = WeeklyDateUtils.getLatestCompletedWeekRange(
      referenceDate,
    );
    final previousRange = WeeklyDateUtils.getPreviousCompletedWeekRange(
      referenceDate,
    );

    final latestWeekTx = eligibleTransactions
        .where(
          (t) =>
              !t.date.isBefore(latestRange.start) &&
              t.date.isBefore(latestRange.end),
        )
        .toList();

    final previousWeekTx = eligibleTransactions
        .where(
          (t) =>
              !t.date.isBefore(previousRange.start) &&
              t.date.isBefore(previousRange.end),
        )
        .toList();

    final latestWeekTotal = _sumAmount(latestWeekTx);
    final previousWeekTotal = _sumAmount(previousWeekTx);

    final wowComparison = _calculateComparison(
      latestTotal: latestWeekTotal,
      previousTotal: previousWeekTotal,
    );

    final dailySpending = _calculateDailySpending(
      weekStart: latestRange.start,
      transactions: latestWeekTx,
    );

    final topCategories = _groupCategorySpending(latestWeekTx).take(3).toList();

    final categoryComparisons = _calculateCategoryComparisons(
      latestTx: latestWeekTx,
      previousTx: previousWeekTx,
    );

    final twelveWeekTrend = _calculateTwelveWeekTrend(
      referenceDate: referenceDate,
      eligibleTransactions: eligibleTransactions,
    );

    return WeeklyReport(
      latestWeekStart: latestRange.start,
      latestWeekEnd: latestRange.end,
      previousWeekStart: previousRange.start,
      previousWeekEnd: previousRange.end,
      latestWeekTotal: latestWeekTotal,
      previousWeekTotal: previousWeekTotal,
      absoluteDifference: latestWeekTotal - previousWeekTotal,
      percentageDifference: wowComparison.percentageDifference,
      direction: wowComparison.direction,
      latestWeekTransactionCount: latestWeekTx.length,
      previousWeekTransactionCount: previousWeekTx.length,
      dailySpending: dailySpending,
      topCategories: topCategories,
      categoryComparisons: categoryComparisons,
      twelveWeekTrend: twelveWeekTrend,
    );
  }

  static double _sumAmount(List<Transaction> txs) {
    return txs.fold<double>(0.0, (sum, tx) => sum + tx.amount);
  }

  static ({double? percentageDifference, SpendingDirection direction})
  _calculateComparison({
    required double latestTotal,
    required double previousTotal,
  }) {
    if (previousTotal == 0.0 && latestTotal == 0.0) {
      return (
        percentageDifference: 0.0,
        direction: SpendingDirection.unchanged,
      );
    }

    if (previousTotal == 0.0 && latestTotal > 0.0) {
      return (
        percentageDifference: null,
        direction: SpendingDirection.startedFromZero,
      );
    }

    if (previousTotal > 0.0 && latestTotal == 0.0) {
      return (
        percentageDifference: -100.0,
        direction: SpendingDirection.decreased,
      );
    }

    final diff = latestTotal - previousTotal;
    final pct = (diff / previousTotal) * 100.0;

    if (diff > 0) {
      return (
        percentageDifference: pct,
        direction: SpendingDirection.increased,
      );
    } else if (diff < 0) {
      return (
        percentageDifference: pct,
        direction: SpendingDirection.decreased,
      );
    } else {
      return (
        percentageDifference: 0.0,
        direction: SpendingDirection.unchanged,
      );
    }
  }

  static List<DailySpending> _calculateDailySpending({
    required DateTime weekStart,
    required List<Transaction> transactions,
  }) {
    final result = <DailySpending>[];
    for (var i = 0; i < 7; i++) {
      final dayDate = DateTime(
        weekStart.year,
        weekStart.month,
        weekStart.day + i,
      );
      final dayNext = DateTime(dayDate.year, dayDate.month, dayDate.day + 1);
      final dayTxs = transactions
          .where((t) => !t.date.isBefore(dayDate) && t.date.isBefore(dayNext))
          .toList();
      result.add(
        DailySpending(
          date: dayDate,
          total: _sumAmount(dayTxs),
          transactionCount: dayTxs.length,
        ),
      );
    }
    return result;
  }

  static List<CategorySpending> _groupCategorySpending(
    List<Transaction> transactions,
  ) {
    final Map<
      int,
      ({String name, String? icon, int? color, double total, int count})
    >
    map = {};

    for (final tx in transactions) {
      final catId = tx.categoryId;
      if (catId == null) continue;

      final name = tx.categoryName ?? 'Others';
      final existing = map[catId];
      if (existing == null) {
        map[catId] = (
          name: name,
          icon: tx.categoryIcon,
          color: tx.categoryColor,
          total: tx.amount,
          count: 1,
        );
      } else {
        map[catId] = (
          name: existing.name,
          icon: existing.icon ?? tx.categoryIcon,
          color: existing.color ?? tx.categoryColor,
          total: existing.total + tx.amount,
          count: existing.count + 1,
        );
      }
    }

    final list = map.entries.map((e) {
      return CategorySpending(
        categoryId: e.key,
        categoryName: e.value.name,
        categoryIcon: e.value.icon,
        categoryColor: e.value.color,
        total: e.value.total,
        transactionCount: e.value.count,
      );
    }).toList();

    list.sort((a, b) => b.total.compareTo(a.total));
    return list;
  }

  static List<CategoryComparison> _calculateCategoryComparisons({
    required List<Transaction> latestTx,
    required List<Transaction> previousTx,
  }) {
    final latestGrouped = _groupCategorySpendingMap(latestTx);
    final previousGrouped = _groupCategorySpendingMap(previousTx);

    final allCategoryIds = {...latestGrouped.keys, ...previousGrouped.keys};
    final list = <CategoryComparison>[];

    for (final catId in allCategoryIds) {
      final latestInfo = latestGrouped[catId];
      final previousInfo = previousGrouped[catId];

      final categoryName = latestInfo?.name ?? previousInfo?.name ?? 'Others';
      final categoryIcon = latestInfo?.icon ?? previousInfo?.icon;
      final categoryColor = latestInfo?.color ?? previousInfo?.color;

      final latestTotal = latestInfo?.total ?? 0.0;
      final previousTotal = previousInfo?.total ?? 0.0;
      final absDiff = latestTotal - previousTotal;

      final comp = _calculateComparison(
        latestTotal: latestTotal,
        previousTotal: previousTotal,
      );

      list.add(
        CategoryComparison(
          categoryId: catId,
          categoryName: categoryName,
          categoryIcon: categoryIcon,
          categoryColor: categoryColor,
          latestTotal: latestTotal,
          previousTotal: previousTotal,
          absoluteDifference: absDiff,
          percentageDifference: comp.percentageDifference,
          direction: comp.direction,
        ),
      );
    }

    list.sort((a, b) {
      final cmp = b.latestTotal.compareTo(a.latestTotal);
      if (cmp != 0) return cmp;
      return b.absoluteDifference.abs().compareTo(a.absoluteDifference.abs());
    });

    return list;
  }

  static Map<
    int,
    ({String name, String? icon, int? color, double total, int count})
  >
  _groupCategorySpendingMap(List<Transaction> transactions) {
    final Map<
      int,
      ({String name, String? icon, int? color, double total, int count})
    >
    map = {};

    for (final tx in transactions) {
      final catId = tx.categoryId;
      if (catId == null) continue;

      final name = tx.categoryName ?? 'Others';
      final existing = map[catId];
      if (existing == null) {
        map[catId] = (
          name: name,
          icon: tx.categoryIcon,
          color: tx.categoryColor,
          total: tx.amount,
          count: 1,
        );
      } else {
        map[catId] = (
          name: existing.name,
          icon: existing.icon ?? tx.categoryIcon,
          color: existing.color ?? tx.categoryColor,
          total: existing.total + tx.amount,
          count: existing.count + 1,
        );
      }
    }
    return map;
  }

  static List<WeeklyTrendItem> _calculateTwelveWeekTrend({
    required DateTime referenceDate,
    required List<Transaction> eligibleTransactions,
  }) {
    final ranges = WeeklyDateUtils.getTwelveCompletedWeeksRanges(referenceDate);
    final trend = <WeeklyTrendItem>[];

    for (final range in ranges) {
      final weekTxs = eligibleTransactions
          .where(
            (t) => !t.date.isBefore(range.start) && t.date.isBefore(range.end),
          )
          .toList();
      trend.add(
        WeeklyTrendItem(
          startDate: range.start,
          endDate: range.end,
          totalSpending: _sumAmount(weekTxs),
          transactionCount: weekTxs.length,
        ),
      );
    }

    return trend;
  }
}
