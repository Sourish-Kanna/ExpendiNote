import 'dart:io';

import 'package:expend_note/constants/database_constants.dart';
import 'package:expend_note/models/analytics_models.dart';
import 'package:expend_note/models/category.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/repositories/category_repository.dart';
import 'package:expend_note/repositories/transaction_repository.dart';
import 'package:expend_note/services/analytics_service.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('analytics_repo_test_');
    databaseFactory.setDatabasesPath(tempDir.path);
  });

  setUp(() async {
    await DatabaseService.instance.closeDatabase();
    final dbPath = await getDatabasesPath();
    await databaseFactory.deleteDatabase(p.join(dbPath, DbConfig.databaseFile));
    await DatabaseService.instance.database;
  });

  tearDown(() async {
    await DatabaseService.instance.closeDatabase();
  });

  test(
    'SQL filter modes match AnalyticsService in-memory filtering exactly',
    () async {
      final foodId = await CategoryRepository.createCategory(
        Category(name: 'Food', includeInSpendingAnalysis: true),
      );
      final investId = await CategoryRepository.createCategory(
        Category(name: 'Investment', includeInSpendingAnalysis: false),
      );

      final start = DateTime(2025, 3, 1);
      final end = DateTime(2025, 4, 1);

      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Lunch',
          amount: 100,
          date: DateTime(2025, 3, 5, 12, 0),
          categoryId: foodId,
          includeInSpendingAnalysis: true,
        ),
      );
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Reimbursed Lunch',
          amount: 200,
          date: DateTime(2025, 3, 6, 12, 0),
          categoryId: foodId,
          includeInSpendingAnalysis: false,
        ),
      );
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'SIP',
          amount: 500,
          date: DateTime(2025, 3, 7, 12, 0),
          categoryId: investId,
          includeInSpendingAnalysis: true,
        ),
      );
      // Uncategorized record (nullable FK supported by schema / legacy imports)
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Legacy No Category',
          amount: 50,
          date: DateTime(2025, 3, 8, 12, 0),
          categoryId: null,
          includeInSpendingAnalysis: true,
        ),
      );
      // Outside range (at exclusive end)
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'April Breakfast',
          amount: 80,
          date: DateTime(2025, 4, 1, 0, 0),
          categoryId: foodId,
          includeInSpendingAnalysis: true,
        ),
      );

      final allInRange = await TransactionRepository.getTransactionsInDateRange(
        startDate: start,
        endDate: end,
        filter: AnalyticsTransactionFilter.all,
      );
      final includedSql =
          await TransactionRepository.getTransactionsInDateRange(
            startDate: start,
            endDate: end,
            filter: AnalyticsTransactionFilter.includedOnly,
          );
      final excludedSql =
          await TransactionRepository.getTransactionsInDateRange(
            startDate: start,
            endDate: end,
            filter: AnalyticsTransactionFilter.excludedOnly,
          );

      final includedMem = AnalyticsService.filterTransactions(
        allInRange,
        filter: AnalyticsTransactionFilter.includedOnly,
      );
      final excludedMem = AnalyticsService.filterTransactions(
        allInRange,
        filter: AnalyticsTransactionFilter.excludedOnly,
      );

      expect(
        allInRange.map((t) => t.title),
        equals(['Legacy No Category', 'SIP', 'Reimbursed Lunch', 'Lunch']),
      );
      expect(
        includedSql.map((t) => t.id),
        equals(includedMem.map((t) => t.id)),
      );
      expect(
        excludedSql.map((t) => t.id),
        equals(excludedMem.map((t) => t.id)),
      );
      expect(includedSql.map((t) => t.title), equals(['Lunch']));
      expect(
        excludedSql.map((t) => t.title),
        equals(['Legacy No Category', 'SIP', 'Reimbursed Lunch']),
      );
      // Every record carries joined categoryIncludeInSpendingAnalysis metadata
      expect(includedSql.first.categoryIncludeInSpendingAnalysis, isTrue);
      expect(
        excludedSql
            .firstWhere((t) => t.title == 'SIP')
            .categoryIncludeInSpendingAnalysis,
        isFalse,
      );
      expect(
        excludedSql
            .firstWhere((t) => t.title == 'Legacy No Category')
            .categoryIncludeInSpendingAnalysis,
        isNull,
      );
    },
  );
}
