import 'package:expend_note/models/export_models.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ExportDateFilter Tests', () {
    test('Last 7 days date range calculation', () {
      final refDate = DateTime(2026, 6, 15, 14, 30);
      const filter = ExportDateFilter.last7Days();
      final range = filter.getDateRange(refDate);

      // June 15 minus 6 days = June 9 (00:00:00)
      // End date = June 16 (00:00:00)
      expect(range.startDate, equals(DateTime(2026, 6, 9, 0, 0, 0)));
      expect(range.endDate, equals(DateTime(2026, 6, 16, 0, 0, 0)));
    });

    test('Last 30 days date range calculation', () {
      final refDate = DateTime(2026, 6, 15, 14, 30);
      const filter = ExportDateFilter.last30Days();
      final range = filter.getDateRange(refDate);

      expect(range.startDate, equals(DateTime(2026, 5, 17, 0, 0, 0)));
      expect(range.endDate, equals(DateTime(2026, 6, 16, 0, 0, 0)));
    });

    test('Last 90 days date range calculation', () {
      final refDate = DateTime(2026, 6, 15, 14, 30);
      const filter = ExportDateFilter.last90Days();
      final range = filter.getDateRange(refDate);

      expect(range.startDate, equals(DateTime(2026, 3, 18, 0, 0, 0)));
      expect(range.endDate, equals(DateTime(2026, 6, 16, 0, 0, 0)));
    });

    test('Full history date range calculation', () {
      const filter = ExportDateFilter.fullHistory();
      final range = filter.getDateRange();

      expect(range.startDate, equals(DateTime(2000, 1, 1, 0, 0, 0)));
      expect(range.endDate, equals(DateTime(9999, 12, 31, 0, 0, 0)));
    });

    test('Selected month date range calculation (Standard month)', () {
      final filter = ExportDateFilter.selectedMonth(2026, 11);
      final range = filter.getDateRange();

      expect(range.startDate, equals(DateTime(2026, 11, 1, 0, 0, 0)));
      expect(range.endDate, equals(DateTime(2026, 12, 1, 0, 0, 0)));
    });

    test('Selected month date range calculation (December to January boundary)', () {
      final filter = ExportDateFilter.selectedMonth(2026, 12);
      final range = filter.getDateRange();

      expect(range.startDate, equals(DateTime(2026, 12, 1, 0, 0, 0)));
      expect(range.endDate, equals(DateTime(2027, 1, 1, 0, 0, 0)));
    });

    test('Selected month date range calculation (Leap year February 2024)', () {
      final filter = ExportDateFilter.selectedMonth(2024, 2);
      final range = filter.getDateRange();

      expect(range.startDate, equals(DateTime(2024, 2, 1, 0, 0, 0)));
      expect(range.endDate, equals(DateTime(2024, 3, 1, 0, 0, 0)));
    });

    test('Selected month rejects invalid month and year values', () {
      expect(() => ExportDateFilter.selectedMonth(2026, 0), throwsArgumentError);
      expect(() => ExportDateFilter.selectedMonth(2026, 13), throwsArgumentError);
      expect(() => ExportDateFilter.selectedMonth(-1, 5), throwsArgumentError);
      expect(() => ExportDateFilter.selectedMonth(10000, 5), throwsArgumentError);
    });
  });

  group('ExportFilenameGenerator Tests', () {
    test('Generates correct filenames for all formats and date filters', () {
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, const ExportDateFilter.last7Days()),
        equals('expendinote_transactions_last_7_days.csv'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.json, const ExportDateFilter.last30Days()),
        equals('expendinote_transactions_last_30_days.json'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.xlsx, ExportDateFilter.selectedMonth(2026, 11)),
        equals('expendinote_transactions_2026_11.xlsx'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.pdf, const ExportDateFilter.last90Days()),
        equals('expendinote_transactions_last_90_days.pdf'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, const ExportDateFilter.allTime()),
        equals('expendinote_transactions_all_time.csv'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, const ExportDateFilter.thisMonth()),
        equals('expendinote_transactions_this_month.csv'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, const ExportDateFilter.lastMonth()),
        equals('expendinote_transactions_last_month.csv'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, const ExportDateFilter.last3Months()),
        equals('expendinote_transactions_last_3_months.csv'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, const ExportDateFilter.last6Months()),
        equals('expendinote_transactions_last_6_months.csv'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, const ExportDateFilter.thisYear()),
        equals('expendinote_transactions_this_year.csv'),
      );
    });
  });

  group('ExportTransactionMapper Filtering and Sorting Tests', () {
    final transactions = [
      Transaction(
        id: 2,
        title: 'Lunch',
        amount: 50.0,
        date: DateTime(2026, 6, 12, 12, 0),
        categoryName: 'Food',
        includeInSpendingAnalysis: false,
        createdAt: DateTime(2026, 6, 12, 12, 5),
      ),
      Transaction(
        id: 1,
        title: 'Breakfast',
        amount: 30.0,
        date: DateTime(2026, 6, 12, 8, 0),
        categoryName: 'Food',
        includeInSpendingAnalysis: true,
        createdAt: DateTime(2026, 6, 12, 8, 5),
      ),
      Transaction(
        id: 3,
        title: 'Dinner',
        amount: 100.0,
        date: DateTime(2026, 6, 15, 20, 0),
        categoryName: 'Food',
        includeInSpendingAnalysis: true,
        createdAt: DateTime(2026, 6, 15, 20, 5),
      ),
      Transaction(
        id: 4,
        title: 'Old',
        amount: 200.0,
        date: DateTime(2026, 5, 1, 10, 0),
        categoryName: 'Food',
        includeInSpendingAnalysis: true,
        createdAt: DateTime(2026, 5, 1, 10, 5),
      ),
    ];

    test('Filters by half-open interval and retains excluded transactions', () {
      final refDate = DateTime(2026, 6, 15, 23, 59);
      const filter = ExportDateFilter.last7Days();

      final filtered = ExportTransactionMapper.filterAndSort(transactions, filter, referenceDate: refDate);

      expect(filtered.length, equals(3));
      expect(filtered.map((t) => t.id), equals([1, 2, 3]));
    });

    test('Sorts chronologically ascending by date, then by ID ascending', () {
      final refDate = DateTime(2026, 6, 15, 23, 59);
      const filter = ExportDateFilter.last7Days();

      final filtered = ExportTransactionMapper.filterAndSort(transactions, filter, referenceDate: refDate);

      expect(filtered[0].id, equals(1));
      expect(filtered[1].id, equals(2));
      expect(filtered[2].id, equals(3));
    });

    test('Sorts correctly when transactions have identical timestamps using ID tie-breaker', () {
      final txA = Transaction(
        id: 5,
        title: 'A',
        amount: 10.0,
        date: DateTime(2026, 6, 12, 12, 0),
        createdAt: DateTime(2026, 6, 12, 12, 5),
      );
      final txB = Transaction(
        id: 2,
        title: 'B',
        amount: 20.0,
        date: DateTime(2026, 6, 12, 12, 0), // exact same timestamp
        createdAt: DateTime(2026, 6, 12, 12, 5),
      );
      final filter = ExportDateFilter.selectedMonth(2026, 6);
      final sorted = ExportTransactionMapper.filterAndSort([txA, txB], filter);
      expect(sorted[0].id, equals(2)); // lower ID appears first
      expect(sorted[1].id, equals(5));
    });

    test('Shared field mapping and formatting produces expected row (CSV) and map (JSON)', () {
      final tx = Transaction(
        id: 10,
        title: 'Coffee',
        amount: 4.5,
        date: DateTime(2026, 6, 10, 9, 30, 15),
        categoryId: 7,
        categoryName: 'Cafe',
        categoryIcon: 'coffee',
        categoryColor: 0xFF123456,
        description: 'Morning brew',
        includeInSpendingAnalysis: false,
        createdAt: DateTime(2026, 6, 10, 9, 31, 0),
      );

      final row = ExportTransactionMapper.toRow(tx);
      expect(row[0], equals(10));
      expect(row[1], equals('Coffee'));
      expect(row[2], equals(4.5));
      expect(row[3], equals('2026-06-10'));
      expect(row[4], equals('09:30:15'));
      expect(row[5], equals('Cafe'));
      expect(row[6], equals('Morning brew'));
      expect(row[7], equals('No')); // CSV string
      expect(row[8], equals('2026-06-10 09:31:00'));

      final map = ExportTransactionMapper.toMap(tx);
      expect(map['id'], equals(10));
      expect(map['title'], equals('Coffee'));
      expect(map['amount'], equals(4.5));
      expect(map['date'], equals('2026-06-10'));
      expect(map['category'], equals('Cafe'));
      expect(map.containsKey('categoryId'), isFalse);
      expect(map.containsKey('categoryIcon'), isFalse);
      expect(map.containsKey('categoryColor'), isFalse);
      expect(map['description'], equals('Morning brew'));
      expect(map['includeInSpendingAnalysis'], isFalse); // JSON boolean false
    });
  });
}
