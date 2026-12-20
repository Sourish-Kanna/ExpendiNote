import 'package:sqflite/sqflite.dart' as sql;

import '../constants/database_constants.dart';
import '../models/analytics_models.dart';
import '../models/transaction.dart';
import '../services/database_service.dart';
import '../utils/logger.dart';

class TransactionRepository {
  static DatabaseService get _dbService => DatabaseService.instance;

  static Future<int> insertTransaction(Transaction tx) async {
    final db = await _dbService.database;
    final map = tx.toMap();
    final id = await db.insert(
      DbTables.transactions,
      map,
      conflictAlgorithm: sql.ConflictAlgorithm.replace,
    );
    AppLogger.info('Inserted transaction: ${tx.title} (${tx.amount}), id=$id');
    return id;
  }

  static Future<void> insertTransactionsBatch(
    List<Transaction> transactions,
  ) async {
    final db = await _dbService.database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final tx in transactions) {
        batch.insert(
          DbTables.transactions,
          tx.toMap(),
          conflictAlgorithm: sql.ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
    AppLogger.info('Inserted batch of ${transactions.length} transactions');
  }

  static Future<int> updateTransaction(Transaction tx) async {
    if (tx.id == null) {
      throw ArgumentError('Transaction id is required for update');
    }
    final db = await _dbService.database;
    final map = tx.toMap();
    final rows = await db.update(
      DbTables.transactions,
      map,
      where: '${DbCols.id} = ?',
      whereArgs: [tx.id],
    );
    AppLogger.info('Updated transaction ID: ${tx.id}');
    return rows;
  }

  static Future<List<Transaction>> getAllTransactions({
    int? limit,
    int? offset,
  }) async {
    final db = await _dbService.database;
    final q = StringBuffer('''
      SELECT t.*, 
             c.${DbCols.name} AS categoryName,
             c.${DbCols.icon} AS categoryIcon,
             c.${DbCols.color} AS categoryColor,
             c.${DbCols.includeInSpendingAnalysis} AS categoryIncludeInSpendingAnalysis
      FROM ${DbTables.transactions} t 
      LEFT JOIN ${DbTables.categories} c ON t.${DbCols.categoryId} = c.${DbCols.id} 
      ORDER BY SUBSTR(t.${DbCols.date}, 1, 10) DESC, t.${DbCols.id} DESC
      ''');
    if (limit != null) q.write(' LIMIT $limit');
    if (offset != null) q.write(' OFFSET $offset');

    final List<Map<String, dynamic>> maps = await db.rawQuery(q.toString());
    return maps.map((m) => Transaction.fromMap(m)).toList();
  }

  /// Returns raw maps joined with category name for legacy UI components
  static Future<List<Map<String, dynamic>>> getAllWithCategoryName({
    int? limit,
    int? offset,
  }) async {
    final db = await _dbService.database;
    final q = StringBuffer('''
      SELECT t.*, 
             c.${DbCols.name} AS categoryName,
             c.${DbCols.icon} AS categoryIcon,
             c.${DbCols.color} AS categoryColor
      FROM ${DbTables.transactions} t 
      LEFT JOIN ${DbTables.categories} c ON t.${DbCols.categoryId} = c.${DbCols.id} 
      ORDER BY SUBSTR(t.${DbCols.date}, 1, 10) DESC, t.${DbCols.id} DESC
      ''');
    if (limit != null) q.write(' LIMIT $limit');
    if (offset != null) q.write(' OFFSET $offset');

    final List<Map<String, dynamic>> maps = await db.rawQuery(q.toString());
    return maps;
  }

  static Future<Transaction?> getById(int id) async {
    final db = await _dbService.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT t.*, 
             c.${DbCols.name} AS categoryName,
             c.${DbCols.icon} AS categoryIcon,
             c.${DbCols.color} AS categoryColor,
             c.${DbCols.includeInSpendingAnalysis} AS categoryIncludeInSpendingAnalysis
      FROM ${DbTables.transactions} t 
      LEFT JOIN ${DbTables.categories} c ON t.${DbCols.categoryId} = c.${DbCols.id} 
      WHERE t.${DbCols.id} = ? 
      LIMIT 1
      ''',
      [id],
    );
    if (maps.isEmpty) return null;
    return Transaction.fromMap(maps.first);
  }

  static Future<int> deleteTransaction(int id) async {
    final db = await _dbService.database;
    final rows = await db.delete(
      DbTables.transactions,
      where: '${DbCols.id} = ?',
      whereArgs: [id],
    );
    AppLogger.info('Deleted transaction ID: $id');
    return rows;
  }

  static Future<List<Map<String, dynamic>>> searchTransactions(
    String keyword,
  ) async {
    final db = await _dbService.database;
    final searchPattern = '%${keyword.trim().toLowerCase()}%';

    return await db.rawQuery(
      '''
      SELECT t.${DbCols.id}, t.${DbCols.title}, t.${DbCols.amount}, 
             t.${DbCols.date}, COALESCE(c.${DbCols.name}, '') AS category, 
             t.${DbCols.description} 
      FROM ${DbTables.transactions} t 
      LEFT JOIN ${DbTables.categories} c ON t.${DbCols.categoryId} = c.${DbCols.id} 
      WHERE LOWER(t.${DbCols.title}) LIKE ? 
         OR LOWER(t.${DbCols.description}) LIKE ? 
         OR LOWER(c.${DbCols.name}) LIKE ? 
      ORDER BY SUBSTR(t.${DbCols.date}, 1, 10) DESC, t.${DbCols.id} DESC
      ''',
      [searchPattern, searchPattern, searchPattern],
    );
  }

  static Future<void> updateTransactionsIncludeInAnalysisForCategory(
    int categoryId,
    bool include,
  ) async {
    final db = await _dbService.database;
    await db.update(
      DbTables.transactions,
      {DbCols.includeInSpendingAnalysis: include ? 1 : 0},
      where: '${DbCols.categoryId} = ?',
      whereArgs: [categoryId],
    );
    AppLogger.info(
      'Updated includeInSpendingAnalysis=$include for transactions in category ID: $categoryId',
    );
  }

  /// Returns transactions within the date range `[startDate, endDate)` (startDate inclusive, endDate exclusive)
  /// filtered using the unified [AnalyticsTransactionFilter] eligibility rules.
  ///
  /// Eligibility rules:
  /// - `includedOnly`: `t.includeInSpendingAnalysis = 1 AND c.includeInSpendingAnalysis = 1`
  /// - `excludedOnly`: `NOT (t.includeInSpendingAnalysis = 1 AND COALESCE(c.includeInSpendingAnalysis, 0) = 1)`
  /// - `all`: no eligibility filtering
  static Future<List<Transaction>> getTransactionsInDateRange({
    required DateTime startDate,
    required DateTime endDate,
    AnalyticsTransactionFilter filter = AnalyticsTransactionFilter.includedOnly,
  }) async {
    final db = await _dbService.database;
    final eligibilityClause = switch (filter) {
      AnalyticsTransactionFilter.includedOnly =>
        ' AND t.${DbCols.includeInSpendingAnalysis} = 1'
            ' AND c.${DbCols.includeInSpendingAnalysis} = 1',
      AnalyticsTransactionFilter.excludedOnly =>
        ' AND NOT (t.${DbCols.includeInSpendingAnalysis} = 1'
            ' AND COALESCE(c.${DbCols.includeInSpendingAnalysis}, 0) = 1)',
      AnalyticsTransactionFilter.all => '',
    };

    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT t.*, 
             c.${DbCols.name} AS categoryName,
             c.${DbCols.icon} AS categoryIcon,
             c.${DbCols.color} AS categoryColor,
             c.${DbCols.includeInSpendingAnalysis} AS categoryIncludeInSpendingAnalysis
      FROM ${DbTables.transactions} t 
      LEFT JOIN ${DbTables.categories} c ON t.${DbCols.categoryId} = c.${DbCols.id} 
      WHERE t.${DbCols.date} >= ? 
        AND t.${DbCols.date} < ?$eligibilityClause
      ORDER BY SUBSTR(t.${DbCols.date}, 1, 10) DESC, t.${DbCols.id} DESC
      ''',
      [startDate.toIso8601String(), endDate.toIso8601String()],
    );
    return maps.map((m) => Transaction.fromMap(m)).where((tx) {
      return !tx.date.isBefore(startDate) && tx.date.isBefore(endDate);
    }).toList();
  }

  /// Returns transactions within the date range `[startDate, endDate)` (startDate inclusive, endDate exclusive)
  /// that satisfy both transaction-level and category-level spending analysis eligibility rules.
  static Future<List<Transaction>> getEligibleTransactionsInDateRange({
    required DateTime startDate,
    required DateTime endDate,
  }) {
    return getTransactionsInDateRange(
      startDate: startDate,
      endDate: endDate,
      filter: AnalyticsTransactionFilter.includedOnly,
    );
  }

  static Future<double> getCategoryMonthlySpending({
    int? categoryId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final db = await _dbService.database;
    String whereClause;
    List<Object?> whereArgs;
    if (categoryId == null) {
      whereClause =
          't.${DbCols.categoryId} IS NULL AND t.${DbCols.date} >= ? AND t.${DbCols.date} < ? AND t.${DbCols.includeInSpendingAnalysis} = 1';
      whereArgs = [startDate.toIso8601String(), endDate.toIso8601String()];
    } else {
      whereClause =
          't.${DbCols.categoryId} = ? AND t.${DbCols.date} >= ? AND t.${DbCols.date} < ? AND t.${DbCols.includeInSpendingAnalysis} = 1 AND (c.${DbCols.includeInSpendingAnalysis} = 1 OR c.${DbCols.includeInSpendingAnalysis} IS NULL)';
      whereArgs = [
        categoryId,
        startDate.toIso8601String(),
        endDate.toIso8601String(),
      ];
    }

    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT SUM(t.${DbCols.amount}) AS total
      FROM ${DbTables.transactions} t 
      LEFT JOIN ${DbTables.categories} c ON t.${DbCols.categoryId} = c.${DbCols.id} 
      WHERE $whereClause
      ''', whereArgs);
    if (maps.isEmpty || maps.first['total'] == null) return 0.0;
    final rawTotal = maps.first['total'];
    if (rawTotal is num) return rawTotal.toDouble();
    if (rawTotal is String) return double.tryParse(rawTotal) ?? 0.0;
    return 0.0;
  }

  static Future<int> getCategoryMonthlyTransactionCount({
    int? categoryId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final db = await _dbService.database;
    String whereClause;
    List<Object?> whereArgs;
    if (categoryId == null) {
      whereClause =
          't.${DbCols.categoryId} IS NULL AND t.${DbCols.date} >= ? AND t.${DbCols.date} < ?';
      whereArgs = [startDate.toIso8601String(), endDate.toIso8601String()];
    } else {
      whereClause =
          't.${DbCols.categoryId} = ? AND t.${DbCols.date} >= ? AND t.${DbCols.date} < ?';
      whereArgs = [
        categoryId,
        startDate.toIso8601String(),
        endDate.toIso8601String(),
      ];
    }

    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT COUNT(*) AS cnt
      FROM ${DbTables.transactions} t 
      WHERE $whereClause
      ''', whereArgs);
    if (maps.isEmpty || maps.first['cnt'] == null) return 0;
    return (maps.first['cnt'] as num).toInt();
  }
}
