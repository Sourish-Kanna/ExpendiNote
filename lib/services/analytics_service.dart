import 'package:intl/intl.dart';

import '../models/analytics_models.dart';
import '../models/transaction.dart';
import '../repositories/transaction_repository.dart';

/// Centralized, UI-independent analytics calculation engine.
///
/// Enforces one unified eligibility rule across all analytics screens, charts,
/// and insights:
/// - A transaction is **included** when `tx.includeInSpendingAnalysis == true`
///   AND its category exists with `category.includeInSpendingAnalysis == true`.
/// - A transaction is **excluded** otherwise (transaction flag is `false`,
///   category flag is `false`, or category is missing/null).
/// - `Investment` is treated as an ordinary category with no special analytics
///   classification or override.
class AnalyticsService {
  const AnalyticsService._();

  /// Loads transactions for [range] from SQLite using [filter].
  static Future<List<Transaction>> loadTransactions({
    required AnalyticsDateRange range,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
  }) {
    return TransactionRepository.getTransactionsInDateRange(
      startDate: range.start,
      endDate: range.end,
      filter: filter,
    );
  }

  /// Determines whether [tx] is eligible for ordinary spending analysis.
  ///
  /// Uses `tx.categoryIncludeInSpendingAnalysis` when available (always populated
  /// by [TransactionRepository] joins), falling back to [categoryEligibilityById].
  static bool isIncludedTransaction(
    Transaction tx, {
    Map<int, bool>? categoryEligibilityById,
  }) {
    if (!tx.includeInSpendingAnalysis) return false;
    final categoryId = tx.categoryId;
    if (categoryId == null) return false;

    final categoryEligible =
        tx.categoryIncludeInSpendingAnalysis ??
        categoryEligibilityById?[categoryId];
    return categoryEligible == true;
  }

  /// Returns `true` if [tx] matches [filter] under the unified eligibility rules.
  static bool matchesFilter(
    Transaction tx,
    AnalyticsTransactionFilter filter, {
    Map<int, bool>? categoryEligibilityById,
  }) {
    return switch (filter) {
      AnalyticsTransactionFilter.all => true,
      AnalyticsTransactionFilter.includedOnly => isIncludedTransaction(
        tx,
        categoryEligibilityById: categoryEligibilityById,
      ),
      AnalyticsTransactionFilter.excludedOnly => !isIncludedTransaction(
        tx,
        categoryEligibilityById: categoryEligibilityById,
      ),
    };
  }

  /// Filters [transactions] by optional [range] and [filter], preserving the
  /// project ordering invariant (date descending, then id descending).
  static List<Transaction> filterTransactions(
    List<Transaction> transactions, {
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    AnalyticsDateRange? range,
    Map<int, bool>? categoryEligibilityById,
  }) {
    final filtered = transactions.where((tx) {
      if (range != null && !range.contains(tx.date)) return false;
      return matchesFilter(
        tx,
        filter,
        categoryEligibilityById: categoryEligibilityById,
      );
    }).toList();

    filtered.sort(_compareTransactionsDesc);
    return filtered;
  }

  /// Calculates overall spending metrics for [range] and [filter].
  static SpendingOverviewMetrics calculateOverviewMetrics({
    required List<Transaction> transactions,
    required AnalyticsDateRange range,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    Map<int, bool>? categoryEligibilityById,
  }) {
    final filtered = filterTransactions(
      transactions,
      filter: filter,
      range: range,
      categoryEligibilityById: categoryEligibilityById,
    );

    final totalDays = range.dayCount;
    if (filtered.isEmpty) {
      return SpendingOverviewMetrics(
        totalAmount: 0.0,
        transactionCount: 0,
        averageTransactionAmount: 0.0,
        minTransactionAmount: 0.0,
        maxTransactionAmount: 0.0,
        averagePerDay: 0.0,
        averagePerWeek: 0.0,
        averagePerMonth: null,
        totalDays: totalDays,
        daysWithTransactions: 0,
        daysWithoutTransactions: totalDays,
        highestSpendingDay: null,
        isMonthToDate: range.isMonthToDate,
      );
    }

    var totalAmount = 0.0;
    var minAmount = filtered.first.amount;
    var maxAmount = filtered.first.amount;
    final dayTotals = <DateTime, double>{};
    final dayCounts = <DateTime, int>{};

    for (final tx in filtered) {
      totalAmount += tx.amount;
      if (tx.amount < minAmount) minAmount = tx.amount;
      if (tx.amount > maxAmount) maxAmount = tx.amount;

      final dayKey = _normalizeDay(tx.date);
      dayTotals[dayKey] = (dayTotals[dayKey] ?? 0.0) + tx.amount;
      dayCounts[dayKey] = (dayCounts[dayKey] ?? 0) + 1;
    }

    final daysWithTransactions = dayTotals.length;
    final daysWithoutTransactions = (totalDays - daysWithTransactions).clamp(
      0,
      totalDays,
    );

    DailySpendingPoint? highestDay;
    for (final entry in dayTotals.entries) {
      final candidate = DailySpendingPoint(
        date: entry.key,
        totalAmount: entry.value,
        transactionCount: dayCounts[entry.key] ?? 0,
      );
      if (highestDay == null ||
          candidate.totalAmount > highestDay.totalAmount ||
          (candidate.totalAmount == highestDay.totalAmount &&
              candidate.date.isAfter(highestDay.date))) {
        highestDay = candidate;
      }
    }

    final averagePerDay = totalDays > 0 ? totalAmount / totalDays : 0.0;
    final averagePerWeek = totalDays > 0 ? averagePerDay * 7.0 : 0.0;
    // Never project or pro-rate a partial month-to-date period.
    final averagePerMonth = (!range.isMonthToDate && totalDays >= 28)
        ? averagePerDay * 30.0
        : null;

    return SpendingOverviewMetrics(
      totalAmount: totalAmount,
      transactionCount: filtered.length,
      averageTransactionAmount: totalAmount / filtered.length,
      minTransactionAmount: minAmount,
      maxTransactionAmount: maxAmount,
      averagePerDay: averagePerDay,
      averagePerWeek: averagePerWeek,
      averagePerMonth: averagePerMonth,
      totalDays: totalDays,
      daysWithTransactions: daysWithTransactions,
      daysWithoutTransactions: daysWithoutTransactions,
      highestSpendingDay: highestDay,
      isMonthToDate: range.isMonthToDate,
    );
  }

  /// Calculates category-level breakdown sorted by total descending.
  ///
  /// Uses the exact same eligibility and filter rules as [calculateOverviewMetrics].
  static List<CategoryBreakdownItem> calculateCategoryBreakdown({
    required List<Transaction> transactions,
    AnalyticsDateRange? range,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    Map<int, bool>? categoryEligibilityById,
    int maxFrequentTitles = 3,
  }) {
    final filtered = filterTransactions(
      transactions,
      filter: filter,
      range: range,
      categoryEligibilityById: categoryEligibilityById,
    );
    if (filtered.isEmpty) return const [];

    final grouped = <int?, List<Transaction>>{};
    var overallTotal = 0.0;

    for (final tx in filtered) {
      grouped.putIfAbsent(tx.categoryId, () => []).add(tx);
      overallTotal += tx.amount;
    }

    final items = <CategoryBreakdownItem>[];
    for (final entry in grouped.entries) {
      final categoryTxs = entry.value;
      var categoryTotal = 0.0;
      var minAmount = categoryTxs.first.amount;
      var maxAmount = categoryTxs.first.amount;
      Transaction largestTx = categoryTxs.first;

      for (final tx in categoryTxs) {
        categoryTotal += tx.amount;
        if (tx.amount < minAmount) minAmount = tx.amount;
        if (tx.amount > maxAmount) maxAmount = tx.amount;
        if (tx.amount > largestTx.amount ||
            (tx.amount == largestTx.amount &&
                _compareTransactionsDesc(tx, largestTx) < 0)) {
          largestTx = tx;
        }
      }

      final sample = categoryTxs.first;
      final categoryName = (sample.categoryName?.trim().isNotEmpty == true)
          ? sample.categoryName!.trim()
          : (entry.key == null ? 'Uncategorized' : 'Category ${entry.key}');

      items.add(
        CategoryBreakdownItem(
          categoryId: entry.key,
          categoryName: categoryName,
          categoryIcon: sample.categoryIcon,
          categoryColor: sample.categoryColor,
          totalAmount: categoryTotal,
          percentageOfTotal: overallTotal > 0
              ? (categoryTotal / overallTotal) * 100.0
              : 0.0,
          transactionCount: categoryTxs.length,
          averageTransactionAmount: categoryTotal / categoryTxs.length,
          minTransactionAmount: minAmount,
          maxTransactionAmount: maxAmount,
          largestTransaction: largestTx,
          mostFrequentTitles: _computeFrequentTitles(
            categoryTxs,
            limit: maxFrequentTitles,
          ),
        ),
      );
    }

    items.sort((a, b) {
      final totalCmp = b.totalAmount.compareTo(a.totalAmount);
      if (totalCmp != 0) return totalCmp;
      final nameCmp = a.categoryName.toLowerCase().compareTo(
        b.categoryName.toLowerCase(),
      );
      if (nameCmp != 0) return nameCmp;
      return (a.categoryId ?? -1).compareTo(b.categoryId ?? -1);
    });

    return items;
  }

  /// Calculates chronological monthly trend points covering [range].
  ///
  /// Current-month values are capped at [referenceDate] (inclusive) and marked
  /// with `isPartialMonth = true`. Month-over-month deltas are computed only
  /// between completed historical months so partial months are never compared
  /// as though they were complete.
  static List<MonthlyTrendPoint> calculateMonthlyTrends({
    required List<Transaction> transactions,
    required AnalyticsDateRange range,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    DateTime? referenceDate,
    Map<int, bool>? categoryEligibilityById,
  }) {
    if (!range.end.isAfter(range.start)) return const [];

    final ref = referenceDate ?? DateTime.now();
    final filtered = filterTransactions(
      transactions,
      filter: filter,
      range: range,
      categoryEligibilityById: categoryEligibilityById,
    );

    final lastInclusiveDay = DateTime(
      range.end.year,
      range.end.month,
      range.end.day - 1,
    );

    var cursor = DateTime(range.start.year, range.start.month, 1);
    final endMonth = DateTime(lastInclusiveDay.year, lastInclusiveDay.month, 1);

    final rawPoints = <MonthlyTrendPoint>[];
    while (!cursor.isAfter(endMonth)) {
      final monthRange = AnalyticsDateRange.forMonth(
        cursor.year,
        cursor.month,
        ref,
      );

      // Clip to the caller's range bounds while preserving current-month cap.
      final effectiveStart = monthRange.start.isAfter(range.start)
          ? monthRange.start
          : range.start;
      final effectiveEnd = monthRange.end.isBefore(range.end)
          ? monthRange.end
          : range.end;

      if (effectiveEnd.isAfter(effectiveStart)) {
        var total = 0.0;
        var count = 0;
        for (final tx in filtered) {
          if (!tx.date.isBefore(effectiveStart) &&
              tx.date.isBefore(effectiveEnd)) {
            total += tx.amount;
            count++;
          }
        }

        final isPartial =
            monthRange.isMonthToDate ||
            effectiveStart.isAfter(monthRange.start) ||
            effectiveEnd.isBefore(monthRange.end);

        rawPoints.add(
          MonthlyTrendPoint(
            year: cursor.year,
            month: cursor.month,
            rangeStart: effectiveStart,
            rangeEndExclusive: effectiveEnd,
            totalAmount: total,
            transactionCount: count,
            isPartialMonth: isPartial,
          ),
        );
      }

      cursor = DateTime(cursor.year, cursor.month + 1, 1);
    }

    final result = <MonthlyTrendPoint>[];
    for (var i = 0; i < rawPoints.length; i++) {
      final current = rawPoints[i];
      if (i == 0 || current.isPartialMonth || rawPoints[i - 1].isPartialMonth) {
        result.add(current);
        continue;
      }

      final prevTotal = rawPoints[i - 1].totalAmount;
      final diff = current.totalAmount - prevTotal;
      final pct = prevTotal > 0 ? (diff / prevTotal) * 100.0 : null;

      result.add(
        MonthlyTrendPoint(
          year: current.year,
          month: current.month,
          rangeStart: current.rangeStart,
          rangeEndExclusive: current.rangeEndExclusive,
          totalAmount: current.totalAmount,
          transactionCount: current.transactionCount,
          isPartialMonth: false,
          previousMonthTotal: prevTotal,
          absoluteChange: diff,
          percentageChange: pct,
        ),
      );
    }

    return result;
  }

  /// Calculates chronological daily spending totals for every day in [range].
  static List<DailySpendingPoint> calculateDailySpending({
    required List<Transaction> transactions,
    required AnalyticsDateRange range,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    Map<int, bool>? categoryEligibilityById,
  }) {
    final totalDays = range.dayCount;
    if (totalDays <= 0) return const [];

    final filtered = filterTransactions(
      transactions,
      filter: filter,
      range: range,
      categoryEligibilityById: categoryEligibilityById,
    );

    final dayTotals = <DateTime, double>{};
    final dayCounts = <DateTime, int>{};

    for (final tx in filtered) {
      final dayKey = _normalizeDay(tx.date);
      dayTotals[dayKey] = (dayTotals[dayKey] ?? 0.0) + tx.amount;
      dayCounts[dayKey] = (dayCounts[dayKey] ?? 0) + 1;
    }

    return List.generate(totalDays, (index) {
      final day = DateTime(
        range.start.year,
        range.start.month,
        range.start.day + index,
      );
      return DailySpendingPoint(
        date: day,
        totalAmount: dayTotals[day] ?? 0.0,
        transactionCount: dayCounts[day] ?? 0,
      );
    });
  }

  /// Compares Monday–Friday spending against Saturday–Sunday spending across [range].
  static WeekdayWeekendComparison calculateWeekdayWeekendComparison({
    required List<Transaction> transactions,
    required AnalyticsDateRange range,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    Map<int, bool>? categoryEligibilityById,
  }) {
    final totalDays = range.dayCount;
    var weekdayDays = 0;
    var weekendDays = 0;

    for (var i = 0; i < totalDays; i++) {
      final day = DateTime(
        range.start.year,
        range.start.month,
        range.start.day + i,
      );
      if (_isWeekend(day)) {
        weekendDays++;
      } else {
        weekdayDays++;
      }
    }

    final filtered = filterTransactions(
      transactions,
      filter: filter,
      range: range,
      categoryEligibilityById: categoryEligibilityById,
    );

    var weekdayTotal = 0.0;
    var weekdayCount = 0;
    final weekdayActiveDays = <DateTime>{};

    var weekendTotal = 0.0;
    var weekendCount = 0;
    final weekendActiveDays = <DateTime>{};

    for (final tx in filtered) {
      final day = _normalizeDay(tx.date);
      if (_isWeekend(day)) {
        weekendTotal += tx.amount;
        weekendCount++;
        weekendActiveDays.add(day);
      } else {
        weekdayTotal += tx.amount;
        weekdayCount++;
        weekdayActiveDays.add(day);
      }
    }

    final combinedTotal = weekdayTotal + weekendTotal;
    return WeekdayWeekendComparison(
      weekdayTotal: weekdayTotal,
      weekdayTransactionCount: weekdayCount,
      weekdayDayCount: weekdayDays,
      weekdayActiveDayCount: weekdayActiveDays.length,
      weekdayAveragePerDay: weekdayDays > 0 ? weekdayTotal / weekdayDays : 0.0,
      weekdayPercentage: combinedTotal > 0
          ? (weekdayTotal / combinedTotal) * 100.0
          : 0.0,
      weekendTotal: weekendTotal,
      weekendTransactionCount: weekendCount,
      weekendDayCount: weekendDays,
      weekendActiveDayCount: weekendActiveDays.length,
      weekendAveragePerDay: weekendDays > 0 ? weekendTotal / weekendDays : 0.0,
      weekendPercentage: combinedTotal > 0
          ? (weekendTotal / combinedTotal) * 100.0
          : 0.0,
    );
  }

  /// Calculates a unified weekly summary using [WeeklyDateUtils] conventions
  /// (Sunday inclusive to following Sunday exclusive) and reusing the shared
  /// overview, daily, category, and weekday/weekend calculations.
  static WeeklySummaryMetrics calculateWeeklySummary({
    required List<Transaction> transactions,
    required AnalyticsDateRange weekRange,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    Map<int, bool>? categoryEligibilityById,
  }) {
    final previousWeekStart = DateTime(
      weekRange.start.year,
      weekRange.start.month,
      weekRange.start.day - 7,
    );
    final previousWeekRange = AnalyticsDateRange.forWeekContaining(
      previousWeekStart,
    );

    final overview = calculateOverviewMetrics(
      transactions: transactions,
      range: weekRange,
      filter: filter,
      categoryEligibilityById: categoryEligibilityById,
    );
    final dailySpending = calculateDailySpending(
      transactions: transactions,
      range: weekRange,
      filter: filter,
      categoryEligibilityById: categoryEligibilityById,
    );
    final categoryBreakdown = calculateCategoryBreakdown(
      transactions: transactions,
      range: weekRange,
      filter: filter,
      categoryEligibilityById: categoryEligibilityById,
    );
    final weekdayWeekend = calculateWeekdayWeekendComparison(
      transactions: transactions,
      range: weekRange,
      filter: filter,
      categoryEligibilityById: categoryEligibilityById,
    );

    final previousWeekTxs = filterTransactions(
      transactions,
      filter: filter,
      range: previousWeekRange,
      categoryEligibilityById: categoryEligibilityById,
    );
    final previousWeekTotal = previousWeekTxs.fold<double>(
      0.0,
      (sum, tx) => sum + tx.amount,
    );

    DailySpendingPoint? lowestActiveDay;
    for (final day in dailySpending) {
      if (day.transactionCount == 0) continue;
      if (lowestActiveDay == null ||
          day.totalAmount < lowestActiveDay.totalAmount ||
          (day.totalAmount == lowestActiveDay.totalAmount &&
              day.date.isAfter(lowestActiveDay.date))) {
        lowestActiveDay = day;
      }
    }

    final absoluteChange = overview.totalAmount - previousWeekTotal;
    final double? percentageChange;
    if (previousWeekTotal == 0.0 && overview.totalAmount == 0.0) {
      percentageChange = 0.0;
    } else if (previousWeekTotal == 0.0) {
      percentageChange = null;
    } else {
      percentageChange = (absoluteChange / previousWeekTotal) * 100.0;
    }

    return WeeklySummaryMetrics(
      range: weekRange,
      overview: overview,
      lowestSpendingDay: lowestActiveDay,
      dailySpending: dailySpending,
      categoryBreakdown: categoryBreakdown,
      weekdayWeekend: weekdayWeekend,
      previousWeekRange: previousWeekRange,
      previousWeekTotal: previousWeekTotal,
      previousWeekTransactionCount: previousWeekTxs.length,
      absoluteChange: absoluteChange,
      percentageChange: percentageChange,
    );
  }

  /// Analyzes transactions with `amount <= threshold`.
  ///
  /// [threshold] is explicitly required because meaningful small-expense cutoffs
  /// depend on currency and user preference.
  static SmallExpenseSummary calculateSmallExpenseSummary({
    required List<Transaction> transactions,
    required double threshold,
    AnalyticsDateRange? range,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
    Map<int, bool>? categoryEligibilityById,
    int maxFrequentTitles = 5,
  }) {
    if (threshold < 0) {
      throw ArgumentError.value(threshold, 'threshold', 'Must be >= 0.');
    }

    final filtered = filterTransactions(
      transactions,
      filter: filter,
      range: range,
      categoryEligibilityById: categoryEligibilityById,
    );

    final overallTotal = filtered.fold<double>(
      0.0,
      (sum, tx) => sum + tx.amount,
    );

    final qualifying = filtered.where((tx) => tx.amount <= threshold).toList();
    if (qualifying.isEmpty) {
      return SmallExpenseSummary(
        threshold: threshold,
        qualifyingTransactionCount: 0,
        qualifyingTotalAmount: 0.0,
        averageQualifyingAmount: 0.0,
        percentageOfTotalSpending: 0.0,
        frequentTitles: const [],
        categoryBreakdown: const [],
      );
    }

    final qualifyingTotal = qualifying.fold<double>(
      0.0,
      (sum, tx) => sum + tx.amount,
    );

    return SmallExpenseSummary(
      threshold: threshold,
      qualifyingTransactionCount: qualifying.length,
      qualifyingTotalAmount: qualifyingTotal,
      averageQualifyingAmount: qualifyingTotal / qualifying.length,
      percentageOfTotalSpending: overallTotal > 0
          ? (qualifyingTotal / overallTotal) * 100.0
          : 0.0,
      frequentTitles: _computeFrequentTitles(
        qualifying,
        limit: maxFrequentTitles,
      ),
      categoryBreakdown: calculateCategoryBreakdown(
        transactions: qualifying,
        filter: AnalyticsTransactionFilter.all,
        maxFrequentTitles: maxFrequentTitles,
      ),
    );
  }

  /// Generates 0–5 factual, non-judgmental insights from computed analytics.
  ///
  /// Omits any insight whose underlying data is absent or insufficient.
  static List<AnalyticsInsight> generateInsights({
    required SpendingOverviewMetrics overview,
    required List<CategoryBreakdownItem> categoryBreakdown,
    required List<MonthlyTrendPoint> monthlyTrends,
    required WeekdayWeekendComparison weekdayWeekend,
    required AnalyticsTransactionFilter filter,
    SmallExpenseSummary? smallExpenses,
    String currencySymbol = '',
  }) {
    if (overview.transactionCount == 0 || overview.totalAmount <= 0) {
      return const [];
    }

    final insights = <AnalyticsInsight>[];
    String fmtAmount(double value) {
      if (value >= 10000000) {
        return '$currencySymbol${(value / 10000000).toStringAsFixed(1)}Cr';
      }
      if (value >= 100000) {
        return '$currencySymbol${(value / 100000).toStringAsFixed(1)}L';
      }
      return '$currencySymbol${value.toStringAsFixed(2)}';
    }

    // 1. Largest category share
    if (categoryBreakdown.isNotEmpty) {
      final top = categoryBreakdown.first;
      insights.add(
        AnalyticsInsight(
          type: AnalyticsInsightType.topCategory,
          title: 'Largest Category',
          message:
              '${top.categoryName} accounted for ${top.percentageOfTotal.toStringAsFixed(1)}% '
              '(${fmtAmount(top.totalAmount)}) across ${top.transactionCount} '
              'transaction${top.transactionCount == 1 ? '' : 's'}.',
          filter: filter,
        ),
      );
    }

    // 2. Latest completed month-over-month change (never compares partial month)
    final comparableMonths = monthlyTrends
        .where((m) => m.hasValidComparison)
        .toList();
    if (comparableMonths.isNotEmpty) {
      final latest = comparableMonths.last;
      final diff = latest.absoluteChange ?? 0.0;
      final pct = latest.percentageChange;
      final monthLabel = DateFormat('MMMM yyyy')
          .format(DateTime(latest.year, latest.month, 1));
      if (diff == 0) {
        insights.add(
          AnalyticsInsight(
            type: AnalyticsInsightType.monthOverMonthChange,
            title: 'Monthly Comparison',
            message:
                'Total in $monthLabel matched the previous completed month at '
                '${fmtAmount(latest.totalAmount)}.',
            filter: filter,
          ),
        );
      } else {
        final direction = diff > 0 ? 'higher' : 'lower';
        final pctText = pct != null
            ? ' (${pct.abs().toStringAsFixed(1)}%)'
            : '';
        insights.add(
          AnalyticsInsight(
            type: AnalyticsInsightType.monthOverMonthChange,
            title: 'Monthly Comparison',
            message:
                'Total in $monthLabel was ${fmtAmount(diff.abs())}$pctText '
                '$direction than the previous completed month.',
            filter: filter,
          ),
        );
      }
    }

    // 3. Small-expense contribution (only when caller provided analyzer data)
    if (smallExpenses != null && smallExpenses.qualifyingTransactionCount > 0) {
      insights.add(
        AnalyticsInsight(
          type: AnalyticsInsightType.smallExpenseShare,
          title: 'Small Expenses',
          message:
              '${smallExpenses.qualifyingTransactionCount} '
              'transaction${smallExpenses.qualifyingTransactionCount == 1 ? '' : 's'} '
              'at or below ${fmtAmount(smallExpenses.threshold)} made up '
              '${smallExpenses.percentageOfTotalSpending.toStringAsFixed(1)}% '
              '(${fmtAmount(smallExpenses.qualifyingTotalAmount)}) of the selected total.',
          filter: filter,
        ),
      );
    }

    // 4. Weekday vs. weekend daily average comparison
    if (weekdayWeekend.weekdayDayCount > 0 &&
        weekdayWeekend.weekendDayCount > 0 &&
        (weekdayWeekend.weekdayTotal > 0 || weekdayWeekend.weekendTotal > 0)) {
      if (weekdayWeekend.weekendAveragePerDay >
          weekdayWeekend.weekdayAveragePerDay) {
        insights.add(
          AnalyticsInsight(
            type: AnalyticsInsightType.weekdayVsWeekend,
            title: 'Weekday vs Weekend',
            message:
                'Average daily spending was ${fmtAmount(weekdayWeekend.weekendAveragePerDay)} '
                'on weekends compared with ${fmtAmount(weekdayWeekend.weekdayAveragePerDay)} on weekdays.',
            filter: filter,
          ),
        );
      } else {
        insights.add(
          AnalyticsInsight(
            type: AnalyticsInsightType.weekdayVsWeekend,
            title: 'Weekday vs Weekend',
            message:
                'Average daily spending was ${fmtAmount(weekdayWeekend.weekdayAveragePerDay)} '
                'on weekdays compared with ${fmtAmount(weekdayWeekend.weekendAveragePerDay)} on weekends.',
            filter: filter,
          ),
        );
      }
    }

    // 5. Highest spending day (only meaningful with 2+ active days)
    if (overview.highestSpendingDay != null &&
        overview.daysWithTransactions >= 2) {
      final peak = overview.highestSpendingDay!;
      final dateLabel = DateFormat('MMM d, yyyy').format(peak.date);
      insights.add(
        AnalyticsInsight(
          type: AnalyticsInsightType.highestSpendingDay,
          title: 'Highest Spending Day',
          message:
              '$dateLabel had the highest total at ${fmtAmount(peak.totalAmount)} '
              'across ${peak.transactionCount} '
              'transaction${peak.transactionCount == 1 ? '' : 's'}.',
          filter: filter,
        ),
      );
    }

    return insights.take(5).toList();
  }

  static List<FrequentTransactionTitle> _computeFrequentTitles(
    List<Transaction> transactions, {
    required int limit,
  }) {
    if (limit <= 0 || transactions.isEmpty) return const [];

    final counts = <String, int>{};
    final totals = <String, double>{};
    final displayTitles = <String, String>{};

    for (final tx in transactions) {
      final cleaned = tx.title.trim();
      final key = cleaned.toLowerCase();
      counts[key] = (counts[key] ?? 0) + 1;
      totals[key] = (totals[key] ?? 0.0) + tx.amount;
      displayTitles.putIfAbsent(
        key,
        () => cleaned.isEmpty ? 'Untitled' : cleaned,
      );
    }

    final entries = counts.keys.map((key) {
      return FrequentTransactionTitle(
        title: displayTitles[key]!,
        count: counts[key]!,
        totalAmount: totals[key]!,
      );
    }).toList();

    entries.sort((a, b) {
      final countCmp = b.count.compareTo(a.count);
      if (countCmp != 0) return countCmp;
      final totalCmp = b.totalAmount.compareTo(a.totalAmount);
      if (totalCmp != 0) return totalCmp;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    return entries.take(limit).toList();
  }

  static DateTime _normalizeDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static bool _isWeekend(DateTime date) {
    return date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
  }

  static int _compareTransactionsDesc(Transaction a, Transaction b) {
    final dayA = _normalizeDay(a.date);
    final dayB = _normalizeDay(b.date);
    final dateCmp = dayB.compareTo(dayA);
    if (dateCmp != 0) return dateCmp;
    final idA = a.id ?? -1;
    final idB = b.id ?? -1;
    return idB.compareTo(idA);
  }
}
