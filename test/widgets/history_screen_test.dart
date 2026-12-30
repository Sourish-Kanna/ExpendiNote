import 'dart:io';

import 'package:expend_note/constants/database_constants.dart';
import 'package:expend_note/models/category.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/repositories/category_repository.dart';
import 'package:expend_note/repositories/transaction_repository.dart';
import 'package:expend_note/screens/add_spending_screen.dart';
import 'package:expend_note/screens/analysis/history_screen.dart';
import 'package:expend_note/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('history_widget_test_');
    databaseFactory.setDatabasesPath(tempDir.path);
  });

  setUp(() async {
    await DatabaseService.instance.closeDatabase();
    final dbPath = await getDatabasesPath();
    await databaseFactory.deleteDatabase(p.join(dbPath, DbConfig.databaseFile));
    await DatabaseService.instance.database;

    final categoryId = await CategoryRepository.createCategory(
      Category(id: 1, name: 'Food', icon: 'restaurant', includeInSpendingAnalysis: true),
    );

    await TransactionRepository.insertTransaction(
      Transaction(
        title: 'History Test Transaction',
        amount: 250,
        date: DateTime.now(),
        categoryId: categoryId,
        includeInSpendingAnalysis: true,
      ),
    );
  });

  tearDown(() async {
    await DatabaseService.instance.closeDatabase();
  });

  Future<void> pumpHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: HistoryScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('long press opens Edit and Delete transaction options', (tester) async {
    await pumpHistory(tester);

    await tester.longPress(find.text('History Test Transaction'));
    await tester.pumpAndSettle();

    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('selecting Edit from long-press options opens the transaction in edit mode', (tester) async {
    await pumpHistory(tester);

    await tester.longPress(find.text('History Test Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));

    // AddSpendingScreen starts an asynchronous SQLite category load and shows
    // an indeterminate progress indicator while it is running. Pump the route,
    // allow the query to complete, then pump its state update; do not use
    // pumpAndSettle while the progress indicator is animating.
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(find.text('Edit Spending'), findsOneWidget);
    final editScreenFields = tester.widgetList<TextFormField>(
      find.descendant(
        of: find.byType(AddSpendingScreen),
        matching: find.byType(TextFormField),
      ),
    );
    expect(
      editScreenFields.any(
        (field) => field.controller?.text == 'History Test Transaction',
      ),
      isTrue,
      reason: 'The selected transaction title should be loaded into the edit form.',
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Dispose the route before tearDown closes the shared test database.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('selecting Delete opens the existing delete confirmation', (tester) async {
    await pumpHistory(tester);

    await tester.longPress(find.text('History Test Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Delete Spending?'), findsOneWidget);
    expect(find.text('Are you sure you want to delete this entry?'), findsOneWidget);
  });
}
