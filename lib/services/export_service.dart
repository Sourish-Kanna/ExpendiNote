import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel_plus/excel_plus.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/export_models.dart';
import '../models/transaction.dart' as txmodel;
import '../utils/file_export_helper.dart';
import '../utils/logger.dart';

class ExportResult {
  final String savedLocation;
  final String displayPath;
  final String fileName;
  final String content;
  final Uint8List bytes;

  const ExportResult({
    required this.savedLocation,
    required this.displayPath,
    required this.fileName,
    required this.content,
    required this.bytes,
  });
}

class ExportService {
  Uint8List generateCSVBytes(List<txmodel.Transaction> transactions) {
    final rows = <List<dynamic>>[ExportTransactionMapper.headers];

    for (final t in transactions) {
      rows.add(ExportTransactionMapper.toRow(t));
    }

    final String csvString = CsvEncoder().convert(rows);
    return Uint8List.fromList(utf8.encode(csvString));
  }

  Uint8List generateJSONBytes(List<txmodel.Transaction> transactions) {
    final list = transactions
        .map((t) => ExportTransactionMapper.toMap(t))
        .toList();
    final jsonString = const JsonEncoder.withIndent('  ').convert(list);
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  Uint8List generateXLSXBytes(List<txmodel.Transaction> transactions) {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[sheetName];

    sheet.appendRow(
      ExportTransactionMapper.headers.map(TextCellValue.new).toList(),
    );

    for (final t in transactions) {
      sheet.appendRow([
        t.id != null ? IntCellValue(t.id!) : TextCellValue(''),
        TextCellValue(t.title),
        DoubleCellValue(t.amount),
        TextCellValue(ExportTransactionMapper.dateFormat.format(t.date)),
        TextCellValue(ExportTransactionMapper.timeFormat.format(t.date)),
        t.categoryId != null ? IntCellValue(t.categoryId!) : TextCellValue(''),
        TextCellValue(t.categoryName ?? 'Uncategorized'),
        TextCellValue(t.categoryIcon ?? ''),
        t.categoryColor != null
            ? IntCellValue(t.categoryColor!)
            : TextCellValue(''),
        TextCellValue(t.description ?? ''),
        TextCellValue(t.includeInSpendingAnalysis ? 'Yes' : 'No'),
        TextCellValue(
          ExportTransactionMapper.dateTimeFormat.format(t.createdAt),
        ),
      ]);
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw const FileSystemException('Failed to encode Excel workbook.');
    }
    return Uint8List.fromList(bytes);
  }

  Future<Uint8List> generatePDFBytes(
    List<txmodel.Transaction> transactions,
    ExportDateFilter dateFilter, {
    DateTime? referenceDate,
  }) async {
    final pdf = pw.Document();
    final maxPages = transactions.fold<int>(
      transactions.length + 20,
      (pageLimit, transaction) =>
          pageLimit + (transaction.description?.length ?? 0) ~/ 500,
    );
    final dateRange = dateFilter.getDateRange(referenceDate);
    final dateRangeStr =
        'Period: ${ExportTransactionMapper.dateFormat.format(dateRange.startDate)} to ${ExportTransactionMapper.dateFormat.format(dateRange.endDate.subtract(const Duration(days: 1)))}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        maxPages: maxPages,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'ExpendiNote - Transaction Report',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            dateRangeStr,
            style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey800),
          ),
          pw.SizedBox(height: 16),
          transactions.isEmpty
              ? pw.Center(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 40),
                    child: pw.Text(
                      'No transactions found for the selected period.',
                      style: const pw.TextStyle(
                        fontSize: 14,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ),
                )
              : pw.TableHelper.fromTextArray(
                  headers: ExportTransactionMapper.headers,
                  data: transactions.map((t) {
                    return [
                      t.id?.toString() ?? '',
                      t.title,
                      'Rs. ${t.amount.toStringAsFixed(2)}',
                      ExportTransactionMapper.dateFormat.format(t.date),
                      ExportTransactionMapper.timeFormat.format(t.date),
                      t.categoryId?.toString() ?? '',
                      t.categoryName ?? 'Uncategorized',
                      t.categoryIcon ?? '',
                      t.categoryColor?.toString() ?? '',
                      t.description ?? '',
                      t.includeInSpendingAnalysis ? 'Yes' : 'No',
                      ExportTransactionMapper.dateTimeFormat.format(
                        t.createdAt,
                      ),
                    ];
                  }).toList(),
                  headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: PdfColors.white,
                  ),
                  headerDecoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFF2196F3),
                  ),
                  cellStyle: const pw.TextStyle(fontSize: 7),
                  rowDecoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(
                        color: PdfColors.grey200,
                        width: 0.5,
                      ),
                    ),
                  ),
                  cellAlignments: {
                    0: pw.Alignment.center,
                    2: pw.Alignment.centerRight,
                  },
                ),
        ],
      ),
    );

    return pdf.save();
  }

  Future<Uint8List> generateBytes(
    ExportFormat format,
    List<txmodel.Transaction> transactions,
    ExportDateFilter dateFilter, {
    DateTime? referenceDate,
  }) async {
    final sortedTransactions = ExportTransactionMapper.filterAndSort(
      transactions,
      dateFilter,
      referenceDate: referenceDate,
    );

    switch (format) {
      case ExportFormat.csv:
        return generateCSVBytes(sortedTransactions);
      case ExportFormat.json:
        return generateJSONBytes(sortedTransactions);
      case ExportFormat.xlsx:
        return generateXLSXBytes(sortedTransactions);
      case ExportFormat.pdf:
        return await generatePDFBytes(
          sortedTransactions,
          dateFilter,
          referenceDate: referenceDate,
        );
    }
  }

  Future<ExportResult> export(
    ExportFormat format,
    List<txmodel.Transaction> transactions,
    ExportDateFilter dateFilter, {
    DateTime? referenceDate,
  }) async {
    AppLogger.info(
      'Exporting ${transactions.length} transactions to ${format.name.toUpperCase()}...',
    );

    try {
      final bytes = await generateBytes(
        format,
        transactions,
        dateFilter,
        referenceDate: referenceDate,
      );
      final fileName = ExportFilenameGenerator.generate(format, dateFilter);
      final content = utf8.decode(bytes, allowMalformed: true);

      final savedLocation = await FileExportHelper.saveBytesToDownloads(
        fileName,
        bytes,
        mimeType: format.mimeType,
      );

      AppLogger.info(
        '${format.name.toUpperCase()} export completed successfully at $savedLocation',
      );

      return ExportResult(
        savedLocation: savedLocation,
        displayPath: 'Downloads/ExpendiNote/$fileName',
        fileName: fileName,
        content: content,
        bytes: bytes,
      );
    } catch (e, stackTrace) {
      AppLogger.error(
        '${format.name.toUpperCase()} export failed',
        e,
        stackTrace,
      );
      rethrow;
    }
  }

  /// Backwards-compatible exportToCSV method preserving existing callers.
  Future<ExportResult> exportToCSV(
    List<txmodel.Transaction> transactions,
  ) async {
    AppLogger.info('Exporting ${transactions.length} transactions to CSV...');

    try {
      final rows = <List<dynamic>>[ExportTransactionMapper.headers];
      final sortedTransactions = ExportTransactionMapper.sortTransactions(
        transactions,
      );

      for (final t in sortedTransactions) {
        rows.add(ExportTransactionMapper.toRow(t));
      }

      final String csvString = CsvEncoder().convert(rows);
      final bytes = Uint8List.fromList(utf8.encode(csvString));

      final dateStamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'expendinote_transactions_$dateStamp.csv';

      final savedLocation = await FileExportHelper.saveBytesToDownloads(
        fileName,
        bytes,
        mimeType: ExportFormat.csv.mimeType,
      );

      AppLogger.info('CSV export completed successfully at $savedLocation');

      return ExportResult(
        savedLocation: savedLocation,
        displayPath: 'Downloads/ExpendiNote/$fileName',
        fileName: fileName,
        content: csvString,
        bytes: bytes,
      );
    } catch (e, stackTrace) {
      AppLogger.error('CSV export failed', e, stackTrace);
      rethrow;
    }
  }
}
