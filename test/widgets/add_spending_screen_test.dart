import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;
import 'package:expend_note/services/database_service.dart';
import 'package:expend_note/repositories/category_repository.dart';
import 'package:expend_note/models/category.dart';
import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/screens/add_spending_screen.dart';
import 'package:expend_note/constants/database_constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync(
      'add_spending_widget_test_',
    );
    databaseFactory.setDatabasesPath(tempDir.path);
  });

  setUp(() async {
    await DatabaseService.instance.closeDatabase();
    final dbPath = await getDatabasesPath();
    await databaseFactory.deleteDatabase(p.join(dbPath, DbConfig.databaseFile));
    await DatabaseService.instance.database;

    // Seed test categories
    await CategoryRepository.createCategory(
      Category(
        id: 1,
        name: 'Food',
        icon: 'restaurant',
        includeInSpendingAnalysis: true,
      ),
    );
    await CategoryRepository.createCategory(
      Category(
        id: 2,
        name: 'Investment',
        icon: 'trending_up',
        includeInSpendingAnalysis: false,
      ),
    );
  });

  tearDown(() async {
    await DatabaseService.instance.closeDatabase();
  });

  Widget createWidgetUnderTest({Transaction? transaction}) {
    return MaterialApp(home: AddSpendingScreen(transaction: transaction));
  }

  void configureViewport(
    WidgetTester tester, {
    Size size = const Size(1080, 2400),
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('AddSpendingScreen Widget Tests', () {
    testWidgets(
      'shows validation error when saving without category selection',
      (tester) async {
        configureViewport(tester, size: const Size(1080, 480));
        await tester.pumpWidget(createWidgetUnderTest());
        await tester.runAsync(() async {
          await Future.delayed(const Duration(milliseconds: 100));
        });
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();

        // Enter amount and title so validation reaches category check
        await tester.enterText(
          find.widgetWithText(TextFormField, '0.00'),
          '100',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'What did you spend on?'),
          'Test Title',
        );

        // Tap save button
        final saveBtn = find.widgetWithText(FilledButton, 'Save Spending');
        expect(saveBtn, findsOneWidget);
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        // Category error message should appear in SnackBar / error text
        expect(
          find.text('Please explicitly select a category before saving.'),
          findsOneWidget,
        );
        final categoryLabel = tester.getRect(find.text('Category'));
        final scrollViewport = tester.getRect(
          find.byType(SingleChildScrollView),
        );
        expect(categoryLabel.top, greaterThanOrEqualTo(scrollViewport.top));
        expect(categoryLabel.bottom, lessThanOrEqualTo(scrollViewport.bottom));

        final categoryFocus = tester.widget<Focus>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Focus &&
                widget.focusNode?.debugLabel == 'category-validation',
          ),
        );
        expect(categoryFocus.focusNode!.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets('shows validation error when amount is empty', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      // Select category 'Food'
      final categoryChip = find.text('Food');
      expect(categoryChip, findsOneWidget);
      await tester.tap(categoryChip);
      await tester.pump();

      // Enter title but leave amount empty
      await tester.enterText(
        find.widgetWithText(TextFormField, 'What did you spend on?'),
        'Test Title',
      );

      // Tap save button
      final saveBtn = find.widgetWithText(FilledButton, 'Save Spending');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(find.text('Please enter an amount'), findsNWidgets(2));
    });

    testWidgets('shows title snackbar and focuses the missing title', (
      tester,
    ) async {
      configureViewport(tester, size: const Size(1080, 480));
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await tester.tap(find.text('Food'));
      await tester.pump();
      await tester.enterText(find.widgetWithText(TextFormField, '0.00'), '100');

      final saveBtn = find.widgetWithText(FilledButton, 'Save Spending');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Please enter a title'), findsNWidgets(2));
      final titleInput = tester.widget<EditableText>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'What did you spend on?'),
          matching: find.byType(EditableText),
        ),
      );
      expect(titleInput.focusNode.hasFocus, isTrue);
    });

    testWidgets('pre-fills fields when editing an existing transaction', (
      tester,
    ) async {
      configureViewport(tester);
      final existingTx = Transaction(
        id: 10,
        title: 'Dinner Bill',
        amount: 450.0,
        date: DateTime(2025, 3, 10),
        categoryId: 1,
        description: 'Italian restaurant',
        includeInSpendingAnalysis: true,
      );

      await tester.pumpWidget(createWidgetUnderTest(transaction: existingTx));
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      expect(find.text('Edit Spending'), findsOneWidget);
      expect(find.text('450.0'), findsOneWidget);
      expect(find.text('Dinner Bill'), findsOneWidget);
      expect(find.text('Italian restaurant'), findsOneWidget);
    });

    testWidgets('prompts dialog when changing category during edit', (
      tester,
    ) async {
      configureViewport(tester);
      final existingTx = Transaction(
        id: 10,
        title: 'Monthly SIP',
        amount: 5000.0,
        date: DateTime(2025, 3, 10),
        categoryId: 1, // Food (included)
        includeInSpendingAnalysis: true,
      );

      await tester.pumpWidget(createWidgetUnderTest(transaction: existingTx));
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 100));
      });
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      // Tap on 'Investment' category (default excluded)
      final invChip = find.text('Investment');
      expect(invChip, findsOneWidget);
      await tester.tap(invChip);
      await tester.pump();

      // Dialog should appear asking "Update Spending Analysis Setting?"
      expect(find.text('Update Spending Analysis Setting?'), findsOneWidget);
      expect(find.text('Keep Current'), findsOneWidget);
      expect(find.text('Apply Default'), findsOneWidget);

      // Tap 'Keep Current'
      await tester.tap(find.text('Keep Current'));
      await tester.pump();

      // Dialog dismisses
      expect(find.text('Update Spending Analysis Setting?'), findsNothing);
    });
  });
}
