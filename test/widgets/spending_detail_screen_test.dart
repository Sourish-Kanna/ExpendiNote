import 'dart:io';

import 'package:expend_note/constants/database_constants.dart';
import 'package:expend_note/models/category.dart';
import 'package:expend_note/models/transaction.dart' as txmodel;
import 'package:expend_note/repositories/category_repository.dart';
import 'package:expend_note/repositories/transaction_repository.dart';
import 'package:expend_note/screens/spending_detail_screen.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:expend_note/utils/color_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync(
      'spending_detail_widget_test_',
    );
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

  Future<txmodel.Transaction> createTransaction({
    required int? categoryColor,
    String categoryName = 'Food',
    String? description,
  }) async {
    final categoryId = await CategoryRepository.createCategory(
      Category(name: categoryName, icon: 'restaurant', color: categoryColor),
    );
    final transactionId = await TransactionRepository.insertTransaction(
      txmodel.Transaction(
        title: 'Lunch',
        amount: 64.25,
        date: DateTime(2026, 1, 2, 18, 45),
        categoryId: categoryId,
        description: description,
        includeInSpendingAnalysis: false,
      ),
    );
    return (await TransactionRepository.getById(transactionId))!;
  }

  testWidgets(
    'shows category-colored amount and theme-based detail information',
    (tester) async {
      const categoryColor = Colors.deepPurple;
      final description = List.filled(60, 'A long note').join(' ');
      final transaction = (await tester.runAsync(
        () => createTransaction(
          categoryColor: categoryColor.toARGB32(),
          description: description,
        ),
      ))!;
      final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: colorScheme),
          home: SpendingDetailScreen(transaction: transaction),
        ),
      );

      final amountCard = tester.widget<Card>(
        find.byKey(const ValueKey('spending-detail-amount-card')),
      );
      expect(amountCard.color, categoryColor.withValues(alpha: 0.12));
      expect(find.text('Food'), findsNWidgets(2));
      expect(find.text('₹64.25'), findsOneWidget);
      expect(find.text('Date'), findsOneWidget);
      expect(find.text('Friday, Jan 02, 2026'), findsOneWidget);
      expect(find.text('Spending Analysis'), findsOneWidget);
      expect(find.text('Excluded'), findsOneWidget);
      expect(find.text('Description'), findsOneWidget);
      expect(find.text(description), findsOneWidget);
      expect(find.textContaining('18:45'), findsNothing);

      final amount = tester.widget<Text>(find.text('₹64.25'));
      expect(
        amount.style?.color,
        HSLColor.fromColor(categoryColor).withLightness(0.32).toColor(),
      );
      final dateIcon = tester.widget<Icon>(find.byIcon(Icons.calendar_today));
      expect(dateIcon.color, ColorUtils.fromInt(transaction.categoryColor));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('uses a different category color for another transaction', (
    tester,
  ) async {
    const categoryColor = Colors.green;
    final transaction = (await tester.runAsync(
      () => createTransaction(
        categoryColor: categoryColor.toARGB32(),
        categoryName: 'Transport',
      ),
    ))!;

    await tester.pumpWidget(
      MaterialApp(home: SpendingDetailScreen(transaction: transaction)),
    );

    final amountCard = tester.widget<Card>(
      find.byKey(const ValueKey('spending-detail-amount-card')),
    );
    expect(amountCard.color, categoryColor.withValues(alpha: 0.12));
    expect(find.text('Transport'), findsNWidgets(2));
  });

  testWidgets('falls back to the app theme when category color is missing', (
    tester,
  ) async {
    final transaction = (await tester.runAsync(
      () => createTransaction(categoryColor: null),
    ))!;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: Colors.teal,
      brightness: Brightness.dark,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: colorScheme),
        home: SpendingDetailScreen(transaction: transaction),
      ),
    );

    final amountCard = tester.widget<Card>(
      find.byKey(const ValueKey('spending-detail-amount-card')),
    );
    expect(amountCard.color, colorScheme.primary.withValues(alpha: 0.12));
    final amount = tester.widget<Text>(find.text('₹64.25'));
    expect(
      amount.style?.color,
      HSLColor.fromColor(colorScheme.primary).withLightness(0.78).toColor(),
    );
    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(find.byIcon(Icons.delete), findsOneWidget);
  });

  testWidgets(
    'displays category-colored information icons and Category Insights section',
    (tester) async {
      const categoryColor = Colors.deepPurple;
      final transaction = (await tester.runAsync(
        () => createTransaction(
          categoryColor: categoryColor.toARGB32(),
          categoryName: 'Food',
          description: 'Dinner',
        ),
      ))!;

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(home: SpendingDetailScreen(transaction: transaction)),
        );
        await Future.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.text('Category Insights'), findsOneWidget);
      expect(find.text('Category spending this month'), findsOneWidget);
      expect(find.text('Transactions this month'), findsOneWidget);
      expect(find.text("This transaction's share"), findsOneWidget);

      final expectedColor = ColorUtils.fromInt(transaction.categoryColor);
      final categoryIcon = tester.widget<Icon>(find.byIcon(Icons.restaurant));
      expect(categoryIcon.color, expectedColor);

      final calendarIcon = tester.widget<Icon>(
        find.byIcon(Icons.calendar_today),
      );
      expect(calendarIcon.color, expectedColor);

      final analyticsIcon = tester.widget<Icon>(find.byIcon(Icons.analytics));
      expect(analyticsIcon.color, expectedColor);

      final descriptionIcon = tester.widget<Icon>(
        find.byIcon(Icons.description),
      );
      expect(descriptionIcon.color, expectedColor);
    },
  );
}
