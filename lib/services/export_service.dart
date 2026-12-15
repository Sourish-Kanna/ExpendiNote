import 'package:csv/csv.dart';
import 'package:intl/intl.dart';

import '../models/transaction.dart' as txmodel;
import '../utils/file_export_helper.dart';
import '../utils/logger.dart';

class ExportResult {
  final String savedLocation;
  final String displayPath;
  final String fileName;
  final String content;

  const ExportResult({
    required this.savedLocation,
    required this.displayPath,
    required this.fileName,
    required this.content,
  });
}

class ExportService {
  Future<ExportResult> exportToCSV(
    List<txmodel.Transaction> transactions,
  ) async {
    AppLogger.info('Exporting ${transactions.length} transactions to CSV...');

    try {
      final List<List<dynamic>> rows = [];

      // CSV Header Row
      rows.add([
        'ID',
        'Title',
        'Amount',
        'Date',
        'Time',
        'Category',
        'Description',
        'Include in Spending Analysis',
        'Created At',
      ]);

      final dateFormat = DateFormat('yyyy-MM-dd');
      final timeFormat = DateFormat('HH:mm:ss');
      final dateTimeFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

      // Sort transactions by date DESC, then id DESC (ignoring time-of-day)
      final sortedTransactions = List<txmodel.Transaction>.from(transactions)
        ..sort((a, b) {
          final aDateStr = dateFormat.format(a.date);
          final bDateStr = dateFormat.format(b.date);
          final dateCmp = bDateStr.compareTo(aDateStr);
          if (dateCmp != 0) return dateCmp;
          final aId = a.id ?? 0;
          final bId = b.id ?? 0;
          return bId.compareTo(aId);
        });

      // Populate rows using normalized Transaction schema fields.
      for (final t in sortedTransactions) {
        rows.add([
          t.id ?? '',
          t.title,
          t.amount,
          dateFormat.format(t.date),
          timeFormat.format(t.date),
          t.categoryName ?? 'Uncategorized',
          t.description ?? '',
          t.includeInSpendingAnalysis ? 'Yes' : 'No',
          dateTimeFormat.format(t.createdAt),
        ]);
      }

      final String csvString = csv.encode(rows);

      final dateStamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'expendinote_transactions_$dateStamp.csv';

      final savedLocation = await FileExportHelper.saveToDownloads(
        fileName,
        csvString,
      );

      AppLogger.info('CSV export completed successfully at $savedLocation');

      return ExportResult(
        savedLocation: savedLocation,
        displayPath: 'Downloads/ExpendiNote/$fileName',
        fileName: fileName,
        content: csvString,
      );
    } catch (e, stackTrace) {
      AppLogger.error('CSV export failed', e, stackTrace);
      rethrow;
    }
  }
}
