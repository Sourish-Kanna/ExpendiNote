import 'package:intl/intl.dart';

import '../models/transaction.dart';
import 'analytics_models.dart';

enum ExportFormat {
  csv('csv', 'text/csv'),
  json('json', 'application/json'),
  xlsx('xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
  pdf('pdf', 'application/pdf');

  const ExportFormat(this.extension, this.mimeType);

  final String extension;
  final String mimeType;
}

sealed class ExportDateFilter {
  const ExportDateFilter();

  const factory ExportDateFilter.allTime() = ExportDateFilterAllTime;
  const factory ExportDateFilter.fullHistory() = ExportDateFilterAllTime;
  const factory ExportDateFilter.thisMonth() = ExportDateFilterThisMonth;
  const factory ExportDateFilter.lastMonth() = ExportDateFilterLastMonth;
  const factory ExportDateFilter.last3Months() = ExportDateFilterLast3Months;
  const factory ExportDateFilter.last6Months() = ExportDateFilterLast6Months;
  const factory ExportDateFilter.thisYear() = ExportDateFilterThisYear;
  const factory ExportDateFilter.last7Days() = ExportDateFilterLast7Days;
  const factory ExportDateFilter.last30Days() = ExportDateFilterLast30Days;
  const factory ExportDateFilter.last90Days() = ExportDateFilterLast90Days;

  factory ExportDateFilter.selectedMonth(int year, int month) {
    if (month < 1 || month > 12) {
      throw ArgumentError('Month must be between 1 and 12, got $month');
    }
    if (year < 1 || year > 9999) {
      throw ArgumentError('Year must be between 1 and 9999, got $year');
    }
    return ExportDateFilterSelectedMonth._(year, month);
  }

  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]);

  String get filenameKey;
}

class ExportDateFilterLast7Days extends ExportDateFilter {
  const ExportDateFilterLast7Days();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final ref = referenceDate ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final startDate = today.subtract(const Duration(days: 6));
    final endDate = today.add(const Duration(days: 1));
    return (startDate: startDate, endDate: endDate);
  }

  @override
  String get filenameKey => 'last_7_days';
}

class ExportDateFilterLast30Days extends ExportDateFilter {
  const ExportDateFilterLast30Days();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final ref = referenceDate ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final startDate = today.subtract(const Duration(days: 29));
    final endDate = today.add(const Duration(days: 1));
    return (startDate: startDate, endDate: endDate);
  }

  @override
  String get filenameKey => 'last_30_days';
}

class ExportDateFilterLast90Days extends ExportDateFilter {
  const ExportDateFilterLast90Days();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final ref = referenceDate ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final startDate = today.subtract(const Duration(days: 89));
    final endDate = today.add(const Duration(days: 1));
    return (startDate: startDate, endDate: endDate);
  }

  @override
  String get filenameKey => 'last_90_days';
}

class ExportDateFilterSelectedMonth extends ExportDateFilter {
  final int year;
  final int month;

  const ExportDateFilterSelectedMonth._(this.year, this.month);

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final startDate = DateTime(year, month, 1);
    final endDate = month == 12 ? DateTime(year + 1, 1, 1) : DateTime(year, month + 1, 1);
    return (startDate: startDate, endDate: endDate);
  }

  @override
  String get filenameKey => '${year}_${month.toString().padLeft(2, '0')}';
}

class ExportDateFilterAllTime extends ExportDateFilter {
  const ExportDateFilterAllTime();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    return (startDate: DateTime(2000, 1, 1), endDate: DateTime(9999, 12, 31));
  }

  @override
  String get filenameKey => 'all_time';
}

class ExportDateFilterThisMonth extends ExportDateFilter {
  const ExportDateFilterThisMonth();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final range = AnalyticsDateRange.currentMonth(referenceDate);
    return (startDate: range.start, endDate: range.end);
  }

  @override
  String get filenameKey => 'this_month';
}

class ExportDateFilterLastMonth extends ExportDateFilter {
  const ExportDateFilterLastMonth();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final range = AnalyticsDateRange.lastMonth(referenceDate);
    return (startDate: range.start, endDate: range.end);
  }

  @override
  String get filenameKey => 'last_month';
}

class ExportDateFilterLast3Months extends ExportDateFilter {
  const ExportDateFilterLast3Months();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final range = AnalyticsDateRange.lastNMonths(3, referenceDate);
    return (startDate: range.start, endDate: range.end);
  }

  @override
  String get filenameKey => 'last_3_months';
}

class ExportDateFilterLast6Months extends ExportDateFilter {
  const ExportDateFilterLast6Months();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final range = AnalyticsDateRange.lastNMonths(6, referenceDate);
    return (startDate: range.start, endDate: range.end);
  }

  @override
  String get filenameKey => 'last_6_months';
}

class ExportDateFilterThisYear extends ExportDateFilter {
  const ExportDateFilterThisYear();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([DateTime? referenceDate]) {
    final range = AnalyticsDateRange.thisYear(referenceDate);
    return (startDate: range.start, endDate: range.end);
  }

  @override
  String get filenameKey => 'this_year';
}

class ExportFilenameGenerator {
  static String generate(ExportFormat format, ExportDateFilter dateFilter) {
    return 'expendinote_transactions_${dateFilter.filenameKey}.${format.extension}';
  }
}

class ExportTransactionMapper {
  static final DateFormat dateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat timeFormat = DateFormat('HH:mm:ss');
  static final DateFormat dateTimeFormat = DateFormat('yyyy-MM-dd HH:mm:ss');
  static const List<String> headers = [
    'ID',
    'Title',
    'Amount',
    'Date',
    'Time',
    'Category',
    'Description',
    'Include in Spending Analysis',
    'Created At',
  ];

  static List<dynamic> toRow(Transaction t) {
    return [
      t.id ?? '',
      t.title,
      t.amount,
      dateFormat.format(t.date),
      timeFormat.format(t.date),
      t.categoryName ?? 'Uncategorized',
      t.description ?? '',
      t.includeInSpendingAnalysis ? 'Yes' : 'No',
      dateTimeFormat.format(t.createdAt),
    ];
  }

  static Map<String, dynamic> toMap(Transaction t) {
    return {
      'id': t.id,
      'title': t.title,
      'amount': t.amount,
      'date': dateFormat.format(t.date),
      'time': timeFormat.format(t.date),
      'category': t.categoryName ?? 'Uncategorized',
      'description': t.description ?? '',
      'includeInSpendingAnalysis': t.includeInSpendingAnalysis,
      'createdAt': dateTimeFormat.format(t.createdAt),
    };
  }

  static List<Transaction> sortTransactions(List<Transaction> transactions) {
    final sorted = List<Transaction>.from(transactions)
      ..sort((a, b) {
        final dateCmp = a.date.compareTo(b.date);
        if (dateCmp != 0) return dateCmp;
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });
    return sorted;
  }

  static List<Transaction> filterAndSort(
    List<Transaction> transactions,
    ExportDateFilter dateFilter, {
    DateTime? referenceDate,
  }) {
    final range = dateFilter.getDateRange(referenceDate);
    final filtered = transactions.where((t) {
      return !t.date.isBefore(range.startDate) && t.date.isBefore(range.endDate);
    }).toList();

    return sortTransactions(filtered);
  }
}
