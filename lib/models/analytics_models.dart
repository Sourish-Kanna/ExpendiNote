import 'package:flutter/foundation.dart';

import '../utils/weekly_date_utils.dart';
import 'transaction.dart';

/// Filter mode selecting which transactions participate in analytics.
///
/// Eligibility rules are unified across all analytics views:
/// - A transaction is **included** (eligible for ordinary spending analysis)
///   when `tx.includeInSpendingAnalysis == true` AND its category exists with
///   `category.includeInSpendingAnalysis == true`.
/// - A transaction is **excluded** otherwise (transaction flag is `false`,
///   category flag is `false`, or category is missing/null).
enum AnalyticsTransactionFilter {
  /// Only transactions eligible for ordinary spending analysis.
  includedOnly,

  /// Only transactions excluded from ordinary spending analysis.
  excludedOnly,

  /// Both included and excluded transactions.
  all,
}

/// Supported date range presets for analytics calculations.
enum AnalyticsDateRangePreset { thisMonth, lastMonth, last3Months, last6Months, thisYear, allTime, custom }

/// Immutable calendar date range with an inclusive [start] and exclusive [end].
///
/// Both [start] and [end] are normalized to local midnight (`00:00:00`).
@immutable
class AnalyticsDateRange {
  /// Inclusive start timestamp (`00:00:00`).
  final DateTime start;

  /// Exclusive end timestamp (`00:00:00`).
  final DateTime end;

  /// Preset describing how this range was constructed.
  final AnalyticsDateRangePreset preset;

  /// Whether this range represents the current month-to-date (1st through today inclusive).
  final bool isMonthToDate;

  const AnalyticsDateRange._({
    required this.start,
    required this.end,
    required this.preset,
    required this.isMonthToDate,
  });

  /// Constructs a custom range covering `[startInclusive, endInclusive]` (whole local calendar days).
  factory AnalyticsDateRange.custom({required DateTime startInclusive, required DateTime endInclusive}) {
    final normalizedStart = DateTime(startInclusive.year, startInclusive.month, startInclusive.day);
    final normalizedEndExclusive = DateTime(endInclusive.year, endInclusive.month, endInclusive.day + 1);
    if (!normalizedEndExclusive.isAfter(normalizedStart)) {
      throw ArgumentError('endInclusive must be on or after startInclusive.');
    }
    return AnalyticsDateRange._(
      start: normalizedStart,
      end: normalizedEndExclusive,
      preset: AnalyticsDateRangePreset.custom,
      isMonthToDate: false,
    );
  }

  /// Current calendar month from its 1st day through today inclusive.
  ///
  /// Excludes future dates after [referenceDate] (defaults to `DateTime.now()`).
  factory AnalyticsDateRange.currentMonth([DateTime? referenceDate]) {
    final ref = referenceDate ?? DateTime.now();
    final start = DateTime(ref.year, ref.month, 1);
    final end = DateTime(ref.year, ref.month, ref.day + 1);
    return AnalyticsDateRange._(
      start: start,
      end: end,
      preset: AnalyticsDateRangePreset.thisMonth,
      isMonthToDate: true,
    );
  }

  /// Full preceding completed calendar month relative to [referenceDate].
  factory AnalyticsDateRange.lastMonth([DateTime? referenceDate]) {
    final ref = referenceDate ?? DateTime.now();
    final start = DateTime(ref.year, ref.month - 1, 1);
    final end = DateTime(ref.year, ref.month, 1);
    return AnalyticsDateRange._(
      start: start,
      end: end,
      preset: AnalyticsDateRangePreset.lastMonth,
      isMonthToDate: false,
    );
  }

  /// Range for a specific calendar month `(year, month)`.
  ///
  /// - If `(year, month)` is the current month relative to [referenceDate],
  ///   returns month-to-date `[1st, tomorrow)` with [isMonthToDate] = `true`.
  /// - If `(year, month)` is a historical completed month, returns the full
  ///   calendar month `[1st, next 1st)` with [isMonthToDate] = `false`.
  /// - If `(year, month)` is strictly in the future, returns an empty range
  ///   `[1st, 1st)`.
  factory AnalyticsDateRange.forMonth(int year, int month, [DateTime? referenceDate]) {
    final ref = referenceDate ?? DateTime.now();
    final monthStart = DateTime(year, month, 1);
    final nextMonthStart = DateTime(year, month + 1, 1);
    final endOfToday = DateTime(ref.year, ref.month, ref.day + 1);

    if (monthStart.year == ref.year && monthStart.month == ref.month) {
      return AnalyticsDateRange._(
        start: monthStart,
        end: endOfToday,
        preset: AnalyticsDateRangePreset.thisMonth,
        isMonthToDate: true,
      );
    }

    if (!monthStart.isBefore(endOfToday)) {
      return AnalyticsDateRange._(
        start: monthStart,
        end: monthStart,
        preset: AnalyticsDateRangePreset.custom,
        isMonthToDate: false,
      );
    }

    final isLastMonth =
        monthStart.year == DateTime(ref.year, ref.month - 1, 1).year &&
        monthStart.month == DateTime(ref.year, ref.month - 1, 1).month;

    return AnalyticsDateRange._(
      start: monthStart,
      end: nextMonthStart,
      preset: isLastMonth ? AnalyticsDateRangePreset.lastMonth : AnalyticsDateRangePreset.custom,
      isMonthToDate: false,
    );
  }

  /// Trailing [monthCount] calendar months ending with today inclusive.
  factory AnalyticsDateRange.lastNMonths(int monthCount, [DateTime? referenceDate]) {
    if (monthCount < 1) {
      throw ArgumentError.value(monthCount, 'monthCount', 'Must be >= 1.');
    }
    final ref = referenceDate ?? DateTime.now();
    final start = DateTime(ref.year, ref.month - (monthCount - 1), 1);
    final end = DateTime(ref.year, ref.month, ref.day + 1);
    final preset = switch (monthCount) {
      3 => AnalyticsDateRangePreset.last3Months,
      6 => AnalyticsDateRangePreset.last6Months,
      _ => AnalyticsDateRangePreset.custom,
    };
    return AnalyticsDateRange._(start: start, end: end, preset: preset, isMonthToDate: true);
  }

  /// Year-to-date range from Jan 1 through today inclusive.
  factory AnalyticsDateRange.thisYear([DateTime? referenceDate]) {
    final ref = referenceDate ?? DateTime.now();
    final start = DateTime(ref.year, 1, 1);
    final end = DateTime(ref.year, ref.month, ref.day + 1);
    return AnalyticsDateRange._(start: start, end: end, preset: AnalyticsDateRangePreset.thisYear, isMonthToDate: true);
  }

  /// All-time date range covering from year 2000 through year 9999 (full history).
  factory AnalyticsDateRange.allTime() {
    return AnalyticsDateRange._(
      start: DateTime(2000, 1, 1),
      end: DateTime(9999, 12, 31),
      preset: AnalyticsDateRangePreset.allTime,
      isMonthToDate: false,
    );
  }

  /// Sunday-to-Saturday week containing [date], using [WeeklyDateUtils.getWeekStart].
  factory AnalyticsDateRange.forWeekContaining(DateTime date) {
    final start = WeeklyDateUtils.getWeekStart(date);
    final end = DateTime(start.year, start.month, start.day + 7);
    return AnalyticsDateRange._(start: start, end: end, preset: AnalyticsDateRangePreset.custom, isMonthToDate: false);
  }

  /// Latest completed Sunday-to-Saturday week relative to [referenceDate].
  factory AnalyticsDateRange.latestCompletedWeek([DateTime? referenceDate]) {
    final range = WeeklyDateUtils.getLatestCompletedWeekRange(referenceDate);
    return AnalyticsDateRange._(
      start: range.start,
      end: range.end,
      preset: AnalyticsDateRangePreset.custom,
      isMonthToDate: false,
    );
  }

  /// Previous completed Sunday-to-Saturday week relative to [referenceDate].
  factory AnalyticsDateRange.previousCompletedWeek([DateTime? referenceDate]) {
    final range = WeeklyDateUtils.getPreviousCompletedWeekRange(referenceDate);
    return AnalyticsDateRange._(
      start: range.start,
      end: range.end,
      preset: AnalyticsDateRangePreset.custom,
      isMonthToDate: false,
    );
  }

  /// Number of calendar days covered by `[start, end)`.
  int get dayCount {
    if (!end.isAfter(start)) return 0;
    return DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
  }

  /// Returns `true` if [date] falls within `[start, end)`.
  bool contains(DateTime date) {
    return !date.isBefore(start) && date.isBefore(end);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AnalyticsDateRange &&
        other.start == start &&
        other.end == end &&
        other.preset == preset &&
        other.isMonthToDate == isMonthToDate;
  }

  @override
  int get hashCode => Object.hash(start, end, preset, isMonthToDate);
}

/// Overall aggregated spending metrics for a date range and filter mode.
@immutable
class SpendingOverviewMetrics {
  final double totalAmount;
  final int transactionCount;
  final double averageTransactionAmount;
  final double minTransactionAmount;
  final double maxTransactionAmount;
  final double averagePerDay;
  final double averagePerWeek;
  final double? averagePerMonth;
  final int totalDays;
  final int daysWithTransactions;
  final int daysWithoutTransactions;
  final DailySpendingPoint? highestSpendingDay;
  final bool isMonthToDate;

  const SpendingOverviewMetrics({
    required this.totalAmount,
    required this.transactionCount,
    required this.averageTransactionAmount,
    required this.minTransactionAmount,
    required this.maxTransactionAmount,
    required this.averagePerDay,
    required this.averagePerWeek,
    required this.averagePerMonth,
    required this.totalDays,
    required this.daysWithTransactions,
    required this.daysWithoutTransactions,
    required this.highestSpendingDay,
    required this.isMonthToDate,
  });
}

/// Aggregated statistics for a single transaction title.
@immutable
class FrequentTransactionTitle {
  final String title;
  final int count;
  final double totalAmount;

  const FrequentTransactionTitle({required this.title, required this.count, required this.totalAmount});
}

/// Category-level spending breakdown computed under the active filter mode.
@immutable
class CategoryBreakdownItem {
  final int? categoryId;
  final String categoryName;
  final String? categoryIcon;
  final int? categoryColor;
  final double totalAmount;
  final double percentageOfTotal;
  final int transactionCount;
  final double averageTransactionAmount;
  final double minTransactionAmount;
  final double maxTransactionAmount;
  final Transaction? largestTransaction;
  final List<FrequentTransactionTitle> mostFrequentTitles;

  const CategoryBreakdownItem({
    required this.categoryId,
    required this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    required this.totalAmount,
    required this.percentageOfTotal,
    required this.transactionCount,
    required this.averageTransactionAmount,
    required this.minTransactionAmount,
    required this.maxTransactionAmount,
    this.largestTransaction,
    required this.mostFrequentTitles,
  });
}

/// Monthly spending total and comparison metadata.
///
/// For the current partially completed month ([isPartialMonth] == `true`),
/// month-over-month deltas ([absoluteChange], [percentageChange]) are intentionally
/// `null` so a partial month-to-date total is never compared as if it were complete.
@immutable
class MonthlyTrendPoint {
  final int year;
  final int month;
  final DateTime rangeStart;
  final DateTime rangeEndExclusive;
  final double totalAmount;
  final int transactionCount;
  final bool isPartialMonth;
  final double? previousMonthTotal;
  final double? absoluteChange;
  final double? percentageChange;

  const MonthlyTrendPoint({
    required this.year,
    required this.month,
    required this.rangeStart,
    required this.rangeEndExclusive,
    required this.totalAmount,
    required this.transactionCount,
    required this.isPartialMonth,
    this.previousMonthTotal,
    this.absoluteChange,
    this.percentageChange,
  });

  /// Whether a completed-month-to-completed-month comparison is available.
  bool get hasValidComparison => !isPartialMonth && previousMonthTotal != null;
}

/// Spending aggregated for a single local calendar day.
@immutable
class DailySpendingPoint {
  final DateTime date;
  final double totalAmount;
  final int transactionCount;

  const DailySpendingPoint({required this.date, required this.totalAmount, required this.transactionCount});
}

/// Comparison between Monday–Friday and Saturday–Sunday spending.
@immutable
class WeekdayWeekendComparison {
  final double weekdayTotal;
  final int weekdayTransactionCount;
  final int weekdayDayCount;
  final int weekdayActiveDayCount;
  final double weekdayAveragePerDay;
  final double weekdayPercentage;

  final double weekendTotal;
  final int weekendTransactionCount;
  final int weekendDayCount;
  final int weekendActiveDayCount;
  final double weekendAveragePerDay;
  final double weekendPercentage;

  const WeekdayWeekendComparison({
    required this.weekdayTotal,
    required this.weekdayTransactionCount,
    required this.weekdayDayCount,
    required this.weekdayActiveDayCount,
    required this.weekdayAveragePerDay,
    required this.weekdayPercentage,
    required this.weekendTotal,
    required this.weekendTransactionCount,
    required this.weekendDayCount,
    required this.weekendActiveDayCount,
    required this.weekendAveragePerDay,
    required this.weekendPercentage,
  });
}

/// Analysis of transactions whose amount is less than or equal to [threshold].
@immutable
class SmallExpenseSummary {
  final double threshold;
  final int qualifyingTransactionCount;
  final double qualifyingTotalAmount;
  final double averageQualifyingAmount;
  final double percentageOfTotalSpending;
  final List<FrequentTransactionTitle> frequentTitles;
  final List<CategoryBreakdownItem> categoryBreakdown;

  const SmallExpenseSummary({
    required this.threshold,
    required this.qualifyingTransactionCount,
    required this.qualifyingTotalAmount,
    required this.averageQualifyingAmount,
    required this.percentageOfTotalSpending,
    required this.frequentTitles,
    required this.categoryBreakdown,
  });
}

/// Categories of deterministic, factual analytics insights.
enum AnalyticsInsightType { topCategory, monthOverMonthChange, smallExpenseShare, weekdayVsWeekend, highestSpendingDay }

/// A single factual, non-judgmental insight derived from analytics data.
@immutable
class AnalyticsInsight {
  final AnalyticsInsightType type;
  final String title;
  final String message;
  final AnalyticsTransactionFilter filter;

  const AnalyticsInsight({required this.type, required this.title, required this.message, required this.filter});
}

/// Unified weekly analytics summary built on [WeeklyDateUtils] (Sunday–Saturday)
/// and shared [AnalyticsService] calculations.
@immutable
class WeeklySummaryMetrics {
  final AnalyticsDateRange range;
  final SpendingOverviewMetrics overview;
  final DailySpendingPoint? lowestSpendingDay;
  final List<DailySpendingPoint> dailySpending;
  final List<CategoryBreakdownItem> categoryBreakdown;
  final WeekdayWeekendComparison weekdayWeekend;
  final AnalyticsDateRange previousWeekRange;
  final double previousWeekTotal;
  final int previousWeekTransactionCount;
  final double absoluteChange;
  final double? percentageChange;

  const WeeklySummaryMetrics({
    required this.range,
    required this.overview,
    required this.lowestSpendingDay,
    required this.dailySpending,
    required this.categoryBreakdown,
    required this.weekdayWeekend,
    required this.previousWeekRange,
    required this.previousWeekTotal,
    required this.previousWeekTransactionCount,
    required this.absoluteChange,
    required this.percentageChange,
  });
}
