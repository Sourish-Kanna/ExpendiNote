import 'package:intl/intl.dart';

import '../models/transaction.dart';

enum ExportFormat { csv, json, xlsx, pdf }

sealed class ExportDateFilter {
  const ExportDateFilter();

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

  ({DateTime startDate, DateTime endDate}) getDateRange([
    DateTime? referenceDate,
  ]);

  String get filenameKey;
}

class ExportDateFilterLast7Days extends ExportDateFilter {
  const ExportDateFilterLast7Days();

  @override
  ({DateTime startDate, DateTime endDate}) getDateRange([
    DateTime? referenceDate,
  ]) {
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
  ({DateTime startDate, DateTime endDate}) getDateRange([
    DateTime? referenceDate,
  ]) {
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
  ({DateTime startDate, DateTime endDate}) getDateRange([
    DateTime? referenceDate,
  ]) {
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
  ({DateTime startDate, DateTime endDate}) getDateRange([
    DateTime? referenceDate,
  ]) {
    final startDate = DateTime(year, month, 1);
    final endDate = month == 12
        ? DateTime(year + 1, 1, 1)
        : DateTime(year, month + 1, 1);
    return (startDate: startDate, endDate: endDate);
  }

  @override
  String get filenameKey => '${year}_${month.toString().padLeft(2, '0')}';
}

class ExportFilenameGenerator {
  static String generate(ExportFormat format, ExportDateFilter dateFilter) {
    final ext = switch (format) {
      ExportFormat.csv => 'csv',
      ExportFormat.json => 'json',
      ExportFormat.xlsx => 'xlsx',
      ExportFormat.pdf => 'pdf',
    };
    return 'expendinote_transactions_${dateFilter.filenameKey}.$ext';
  }
}

class ExportTransactionMapper {
  static final DateFormat dateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat timeFormat = DateFormat('HH:mm:ss');
  static final DateFormat dateTimeFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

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
      'id': t.id ?? '',
      'title': t.title,
      'amount': t.amount,
      'date': dateFormat.format(t.date),
      'time': timeFormat.format(t.date),
      'category': t.categoryName ?? 'Uncategorized',
      'description': t.description ?? '',
      'includeInSpendingAnalysis':
          t.includeInSpendingAnalysis, // boolean true/false
      'createdAt': dateTimeFormat.format(t.createdAt),
    };
  }

  static List<Transaction> filterAndSort(
    List<Transaction> transactions,
    ExportDateFilter dateFilter, {
    DateTime? referenceDate,
  }) {
    final range = dateFilter.getDateRange(referenceDate);
    final filtered = transactions.where((t) {
      return !t.date.isBefore(range.startDate) &&
          t.date.isBefore(range.endDate);
    }).toList();

    // Sort chronologically ascending: primary by date ascending, secondary by id ascending
    filtered.sort((a, b) {
      final dateCmp = a.date.compareTo(b.date);
      if (dateCmp != 0) return dateCmp;
      final aId = a.id ?? 0;
      final bId = b.id ?? 0;
      return aId.compareTo(bId);
    });

    return filtered;
  }
}
