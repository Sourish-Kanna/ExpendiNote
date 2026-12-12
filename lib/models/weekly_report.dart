import 'package:flutter/foundation.dart';

/// Indicates the week-over-week spending trend.
enum SpendingDirection { increased, decreased, unchanged, startedFromZero }

@immutable
class DailySpending {
  final DateTime date;
  final double total;
  final int transactionCount;

  const DailySpending({
    required this.date,
    required this.total,
    required this.transactionCount,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DailySpending &&
        other.date == date &&
        other.total == total &&
        other.transactionCount == transactionCount;
  }

  @override
  int get hashCode => Object.hash(date, total, transactionCount);
}

@immutable
class CategorySpending {
  final int categoryId;
  final String categoryName;
  final String? categoryIcon;
  final int? categoryColor;
  final double total;
  final int transactionCount;

  const CategorySpending({
    required this.categoryId,
    required this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    required this.total,
    required this.transactionCount,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CategorySpending &&
        other.categoryId == categoryId &&
        other.categoryName == categoryName &&
        other.categoryIcon == categoryIcon &&
        other.categoryColor == categoryColor &&
        other.total == total &&
        other.transactionCount == transactionCount;
  }

  @override
  int get hashCode {
    return Object.hash(
      categoryId,
      categoryName,
      categoryIcon,
      categoryColor,
      total,
      transactionCount,
    );
  }
}

@immutable
class CategoryComparison {
  final int categoryId;
  final String categoryName;
  final String? categoryIcon;
  final int? categoryColor;
  final double latestTotal;
  final double previousTotal;
  final double absoluteDifference;
  final double? percentageDifference;
  final SpendingDirection direction;

  const CategoryComparison({
    required this.categoryId,
    required this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    required this.latestTotal,
    required this.previousTotal,
    required this.absoluteDifference,
    this.percentageDifference,
    required this.direction,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CategoryComparison &&
        other.categoryId == categoryId &&
        other.categoryName == categoryName &&
        other.categoryIcon == categoryIcon &&
        other.categoryColor == categoryColor &&
        other.latestTotal == latestTotal &&
        other.previousTotal == previousTotal &&
        other.absoluteDifference == absoluteDifference &&
        other.percentageDifference == percentageDifference &&
        other.direction == direction;
  }

  @override
  int get hashCode {
    return Object.hash(
      categoryId,
      categoryName,
      categoryIcon,
      categoryColor,
      latestTotal,
      previousTotal,
      absoluteDifference,
      percentageDifference,
      direction,
    );
  }
}

@immutable
class WeeklyTrendItem {
  final DateTime startDate;
  final DateTime endDate;
  final double totalSpending;
  final int transactionCount;

  const WeeklyTrendItem({
    required this.startDate,
    required this.endDate,
    required this.totalSpending,
    required this.transactionCount,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WeeklyTrendItem &&
        other.startDate == startDate &&
        other.endDate == endDate &&
        other.totalSpending == totalSpending &&
        other.transactionCount == transactionCount;
  }

  @override
  int get hashCode {
    return Object.hash(startDate, endDate, totalSpending, transactionCount);
  }
}

@immutable
class WeeklyReport {
  final DateTime latestWeekStart;
  final DateTime latestWeekEnd;
  final DateTime previousWeekStart;
  final DateTime previousWeekEnd;
  final double latestWeekTotal;
  final double previousWeekTotal;
  final double absoluteDifference;
  final double? percentageDifference;
  final SpendingDirection direction;
  final int latestWeekTransactionCount;
  final int previousWeekTransactionCount;
  final List<DailySpending> dailySpending;
  final List<CategorySpending> topCategories;
  final List<CategoryComparison> categoryComparisons;
  final List<WeeklyTrendItem> twelveWeekTrend;

  const WeeklyReport({
    required this.latestWeekStart,
    required this.latestWeekEnd,
    required this.previousWeekStart,
    required this.previousWeekEnd,
    required this.latestWeekTotal,
    required this.previousWeekTotal,
    required this.absoluteDifference,
    this.percentageDifference,
    required this.direction,
    required this.latestWeekTransactionCount,
    required this.previousWeekTransactionCount,
    required this.dailySpending,
    required this.topCategories,
    required this.categoryComparisons,
    required this.twelveWeekTrend,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WeeklyReport &&
        other.latestWeekStart == latestWeekStart &&
        other.latestWeekEnd == latestWeekEnd &&
        other.previousWeekStart == previousWeekStart &&
        other.previousWeekEnd == previousWeekEnd &&
        other.latestWeekTotal == latestWeekTotal &&
        other.previousWeekTotal == previousWeekTotal &&
        other.absoluteDifference == absoluteDifference &&
        other.percentageDifference == percentageDifference &&
        other.direction == direction &&
        other.latestWeekTransactionCount == latestWeekTransactionCount &&
        other.previousWeekTransactionCount == previousWeekTransactionCount &&
        listEquals(other.dailySpending, dailySpending) &&
        listEquals(other.topCategories, topCategories) &&
        listEquals(other.categoryComparisons, categoryComparisons) &&
        listEquals(other.twelveWeekTrend, twelveWeekTrend);
  }

  @override
  int get hashCode {
    return Object.hash(
      latestWeekStart,
      latestWeekEnd,
      previousWeekStart,
      previousWeekEnd,
      latestWeekTotal,
      previousWeekTotal,
      absoluteDifference,
      percentageDifference,
      direction,
      latestWeekTransactionCount,
      previousWeekTransactionCount,
      Object.hashAll(dailySpending),
      Object.hashAll(topCategories),
      Object.hashAll(categoryComparisons),
      Object.hashAll(twelveWeekTrend),
    );
  }
}
