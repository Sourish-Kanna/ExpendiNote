import 'dart:convert';

import 'package:excel_plus/excel_plus.dart';
import 'package:expend_note/models/export_models.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/services/export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ExportService Generation Tests', () {
    final service = ExportService();

    final transactions = [
      Transaction(
        id: 1,
        title: 'Morning Coffee',
        amount: 4.50,
        date: DateTime(2026, 6, 12, 8, 30, 0),
        categoryId: 11,
        categoryName: 'Cafe',
        categoryIcon: 'coffee',
        categoryColor: 0xFF123456,
        description: 'Espresso',
        includeInSpendingAnalysis: true,
        createdAt: DateTime(2026, 6, 12, 8, 35, 0),
      ),
      Transaction(
        id: 2,
        title: 'Subscription',
        amount: 15.00,
        date: DateTime(2026, 6, 14, 10, 0, 0),
        categoryName: 'Bills',
        description: 'Monthly service',
        includeInSpendingAnalysis: false, // excluded from analysis
        createdAt: DateTime(2026, 6, 14, 10, 5, 0),
      ),
      Transaction(
        id: 3,
        title: 'Lunch',
        amount: 12.50,
        date: DateTime(2026, 6, 15, 12, 15, 0),
        categoryName: 'Food',
        description: 'Sandwich',
        includeInSpendingAnalysis: true,
        createdAt: DateTime(2026, 6, 15, 12, 20, 0),
      ),
      Transaction(
        id: 4,
        title: 'Old Transaction',
        amount: 50.00,
        date: DateTime(2026, 5, 1, 12, 0, 0),
        categoryName: 'Shopping',
        includeInSpendingAnalysis: true,
        createdAt: DateTime(2026, 5, 1, 12, 5, 0),
      ),
    ];

    test('CSV generation applies date filter, chronological ascending sort, and correct headers/fields', () async {
      final filter = const ExportDateFilter.last7Days();
      final refDate = DateTime(2026, 6, 15, 23, 59);

      final bytes = await service.generateBytes(
        ExportFormat.csv,
        transactions,
        filter,
        referenceDate: refDate,
      );

      final csvContent = utf8.decode(bytes);
      final lines = csvContent
          .split('\r\n')
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.length <= 1) {
        final altLines = csvContent
            .split('\n')
            .where((l) => l.isNotEmpty)
            .toList();
        expect(
          altLines.length,
          equals(4),
        ); // Header + 3 transactions (May 1 filtered out)
        expect(altLines[0], contains('ID,Title,Amount'));
        expect(altLines[1], contains('Morning Coffee'));
        expect(altLines[2], contains('Subscription'));
        expect(altLines[3], contains('Lunch'));
      } else {
        expect(lines.length, equals(4));
        expect(lines[0], contains('ID,Title,Amount'));
        expect(lines[1], contains('Morning Coffee'));
        expect(lines[2], contains('Subscription'));
        expect(lines[3], contains('Lunch'));
      }
    });

    test('JSON generation produces valid JSON with boolean includeInSpendingAnalysis', () async {
      final filter = const ExportDateFilter.last7Days();
      final refDate = DateTime(2026, 6, 15, 23, 59);

      final bytes = await service.generateBytes(
        ExportFormat.json,
        transactions,
        filter,
        referenceDate: refDate,
      );

      final jsonString = utf8.decode(bytes);
      final decoded = jsonDecode(jsonString) as List<dynamic>;

      expect(decoded.length, equals(3));
      expect(decoded[0]['title'], equals('Morning Coffee'));
      expect(decoded[0]['includeInSpendingAnalysis'], isTrue);

      expect(decoded[1]['title'], equals('Subscription'));
      expect(
        decoded[1]['includeInSpendingAnalysis'],
        isFalse,
      ); // Genuine boolean false
    });

    test('XLSX generation contains all filtered transaction rows', () async {
      final filter = const ExportDateFilter.last7Days();
      final refDate = DateTime(2026, 6, 15, 23, 59);

      final bytes = await service.generateBytes(
        ExportFormat.xlsx,
        transactions,
        filter,
        referenceDate: refDate,
      );

      expect(bytes, isNotEmpty);
      expect(bytes[0], equals(0x50));
      expect(bytes[1], equals(0x4B));

      final workbook = Excel.decodeBytes(bytes);
      final sheet = workbook[workbook.getDefaultSheet() ?? 'Sheet1'];
      expect(sheet.rows, hasLength(4));
      expect((sheet.rows.first.first!.value as TextCellValue).value.text, 'ID');
      expect(
        (sheet.rows[1][1]!.value as TextCellValue).value.text,
        'Morning Coffee',
      );
      expect((sheet.rows[1][5]!.value as IntCellValue).value, 11);
      expect((sheet.rows[1][6]!.value as TextCellValue).value.text, 'Cafe');
      expect((sheet.rows[1][7]!.value as TextCellValue).value.text, 'coffee');
      expect((sheet.rows[1][8]!.value as IntCellValue).value, 0xFF123456);
      expect((sheet.rows[2][10]!.value as TextCellValue).value.text, 'No');
    });

    test('PDF generation produces non-empty valid PDF bytes', () async {
      final filter = const ExportDateFilter.last7Days();
      final refDate = DateTime(2026, 6, 15, 23, 59);

      final bytes = await service.generateBytes(
        ExportFormat.pdf,
        transactions,
        filter,
        referenceDate: refDate,
      );

      expect(bytes, isNotEmpty);
      final header = utf8.decode(bytes.sublist(0, 4));
      expect(header, equals('%PDF'));
    });

    test(
      'PDF supports long descriptions and paginates large exports',
      () async {
        final filter = ExportDateFilter.selectedMonth(2026, 6);
        final manyTransactions = List.generate(
          90,
          (index) => Transaction(
            id: index + 1,
            title: 'Transaction $index',
            amount: index.toDouble(),
            date: DateTime(2026, 6, 12, 12, 0, index % 60),
            description: List.filled(
              150,
              'Detailed transaction note',
            ).join(' '),
            createdAt: DateTime(2026, 6, 12, 12, 5),
          ),
        );

        final bytes = await service.generateBytes(
          ExportFormat.pdf,
          manyTransactions,
          filter,
        );

        expect(utf8.decode(bytes.sublist(0, 4)), equals('%PDF'));
        expect(
          RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length,
          greaterThan(20),
        );
      },
    );

    test(
      'Empty transaction export handles empty state gracefully across formats',
      () async {
        final filter = ExportDateFilter.selectedMonth(2025, 1);

        final csvBytes = await service.generateBytes(
          ExportFormat.csv,
          transactions,
          filter,
        );
        final jsonBytes = await service.generateBytes(
          ExportFormat.json,
          transactions,
          filter,
        );
        final xlsxBytes = await service.generateBytes(
          ExportFormat.xlsx,
          transactions,
          filter,
        );
        final pdfBytes = await service.generateBytes(
          ExportFormat.pdf,
          transactions,
          filter,
        );

        expect(csvBytes, isNotEmpty);
        expect(jsonDecode(utf8.decode(jsonBytes)), isEmpty);
        expect(xlsxBytes, isNotEmpty);
        expect(pdfBytes, isNotEmpty);
      },
    );

    test('Filename and format consistency', () {
      final filter = ExportDateFilter.selectedMonth(2026, 11);
      expect(
        ExportFilenameGenerator.generate(ExportFormat.csv, filter),
        equals('expendinote_transactions_2026_11.csv'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.json, filter),
        equals('expendinote_transactions_2026_11.json'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.xlsx, filter),
        equals('expendinote_transactions_2026_11.xlsx'),
      );
      expect(
        ExportFilenameGenerator.generate(ExportFormat.pdf, filter),
        equals('expendinote_transactions_2026_11.pdf'),
      );
    });

    test('Formats expose MIME types and extensions for file saving', () {
      expect(ExportFormat.csv.extension, equals('csv'));
      expect(ExportFormat.csv.mimeType, equals('text/csv'));
      expect(ExportFormat.json.mimeType, equals('application/json'));
      expect(
        ExportFormat.xlsx.mimeType,
        equals(
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ),
      );
      expect(ExportFormat.pdf.mimeType, equals('application/pdf'));
    });

    test(
      'JSON keeps nullable transaction IDs and category metadata as null',
      () {
        final tx = Transaction(
          title: 'Uncategorized transaction',
          amount: 5,
          date: DateTime(2026, 6, 12),
          createdAt: DateTime(2026, 6, 12),
        );

        final json = jsonDecode(
          utf8.decode(service.generateJSONBytes([tx])),
        ) as List<dynamic>;
        final exported = json.single as Map<String, dynamic>;

        expect(exported['id'], isNull);
        expect(exported['categoryId'], isNull);
        expect(exported['categoryIcon'], isNull);
        expect(exported['categoryColor'], isNull);
        expect(exported['description'], equals(''));
        expect(exported['includeInSpendingAnalysis'], isTrue);
      },
    );
  });
}
