import 'dart:io';

import 'package:expend_note/constants/database_constants.dart';
import 'package:expend_note/models/category.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/repositories/category_repository.dart';
import 'package:expend_note/repositories/transaction_repository.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('weekly_tx_repo_test_');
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

  group('TransactionRepository.getEligibleTransactionsInDateRange Tests', () {
    final start = DateTime(2025, 10, 6, 0, 0, 0);
    final end = DateTime(2025, 10, 13, 0, 0, 0);

    test('Scenario 7 & 8: Respects transaction and category includeInSpendingAnalysis flags', () async {
      final eligibleCat = await CategoryRepository.createCategory(
        Category(name: 'Food', includeInSpendingAnalysis: true),
      );
      final ineligibleCat = await CategoryRepository.createCategory(
        Category(name: 'ExCat', includeInSpendingAnalysis: false),
      );

      // 1. Fully eligible
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Eligible Tx',
          amount: 50.0,
          date: DateTime(2025, 10, 7, 12, 0),
          categoryId: eligibleCat,
          includeInSpendingAnalysis: true,
        ),
      );

      // 2. Transaction level excluded
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Tx Excluded',
          amount: 100.0,
          date: DateTime(2025, 10, 7, 12, 0),
          categoryId: eligibleCat,
          includeInSpendingAnalysis: false,
        ),
      );

      // 3. Category level excluded
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Cat Excluded',
          amount: 200.0,
          date: DateTime(2025, 10, 7, 12, 0),
          categoryId: ineligibleCat,
          includeInSpendingAnalysis: true,
        ),
      );

      final list =
          await TransactionRepository.getEligibleTransactionsInDateRange(
            startDate: start,
            endDate: end,
          );

      expect(list.length, 1);
      expect(list.first.title, 'Eligible Tx');
      expect(list.first.amount, 50.0);
    });

    test('Scenario 9: Archived category with includeInSpendingAnalysis=true remains eligible', () async {
      final archivedCat = await CategoryRepository.createCategory(
        Category(
          name: 'Archived Groceries',
          isArchived: true,
          includeInSpendingAnalysis: true,
        ),
      );

      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Historical Grocery',
          amount: 75.0,
          date: DateTime(2025, 10, 8, 14, 0),
          categoryId: archivedCat,
          includeInSpendingAnalysis: true,
        ),
      );

      final list =
          await TransactionRepository.getEligibleTransactionsInDateRange(
            startDate: start,
            endDate: end,
          );

      expect(list.length, 1);
      expect(list.first.title, 'Historical Grocery');
    });

    test('Scenario 10: Investment category excluded from analysis', () async {
      final investCat = await CategoryRepository.createCategory(
        Category(name: 'Investment', includeInSpendingAnalysis: false),
      );

      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Mutual Funds',
          amount: 1000.0,
          date: DateTime(2025, 10, 8, 14, 0),
          categoryId: investCat,
          includeInSpendingAnalysis: true,
        ),
      );

      final list =
          await TransactionRepository.getEligibleTransactionsInDateRange(
            startDate: start,
            endDate: end,
          );

      expect(list, isEmpty);
    });

    test('Transactions without category ID are excluded', () async {
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'No Category Tx',
          amount: 50.0,
          date: DateTime(2025, 10, 8, 14, 0),
          categoryId: null,
          includeInSpendingAnalysis: true,
        ),
      );

      final list =
          await TransactionRepository.getEligibleTransactionsInDateRange(
            startDate: start,
            endDate: end,
          );

      expect(list, isEmpty);
    });

    test('Exclusive end boundary is strictly respected', () async {
      final cat = await CategoryRepository.createCategory(
        Category(name: 'Food', includeInSpendingAnalysis: true),
      );

      // Exactly at end boundary (Mon Oct 13 00:00:00)
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Boundary Tx',
          amount: 30.0,
          date: DateTime(2025, 10, 13, 0, 0, 0),
          categoryId: cat,
          includeInSpendingAnalysis: true,
        ),
      );

      // Inside boundary (Sun Oct 12 23:59:59)
      await TransactionRepository.insertTransaction(
        Transaction(
          title: 'Inside Tx',
          amount: 40.0,
          date: DateTime(2025, 10, 12, 23, 59, 59),
          categoryId: cat,
          includeInSpendingAnalysis: true,
        ),
      );

      final list =
          await TransactionRepository.getEligibleTransactionsInDateRange(
            startDate: start,
            endDate: end,
          );

      expect(list.length, 1);
      expect(list.first.title, 'Inside Tx');
    });
  });
}
