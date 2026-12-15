import 'package:expend_note/models/transaction.dart';
import 'package:expend_note/widgets/transaction_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget createWidgetUnderTest(
    Transaction transaction, {
    VoidCallback? onLongPress,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: TransactionCard(
          transaction: transaction,
          onLongPress: onLongPress,
        ),
      ),
    );
  }

  group('TransactionCard Widget Tests', () {
    testWidgets(
      'renders short title, category and formatted date, amount, and action button',
      (tester) async {
        final tx = Transaction(
          id: 1,
          title: 'Taxi',
          amount: 350.0,
          date: DateTime(2026, 12, 15, 14, 30),
          categoryName: 'Transport',
          categoryIcon: 'directions_bus',
          categoryColor: 0xFF2196F3,
        );

        await tester.pumpWidget(createWidgetUnderTest(tx));

        expect(find.text('Taxi'), findsOneWidget);
        expect(find.text('Transport • 15/12'), findsOneWidget);
        expect(find.text('₹350'), findsOneWidget);
        expect(find.byIcon(Icons.more_vert), findsOneWidget);
      },
    );

    testWidgets(
      'allows long title to wrap up to 2 lines with maxLines=2 and TextOverflow.ellipsis',
      (tester) async {
        final longTitle =
            'Supermarket Groceries Purchase with Various Essentials and Extra Items';
        final tx = Transaction(
          id: 2,
          title: longTitle,
          amount: 1450.75,
          date: DateTime(2026, 7, 2, 9, 15),
          categoryName: 'Food',
          categoryIcon: 'restaurant',
          categoryColor: 0xFF4CAF50,
        );

        await tester.pumpWidget(createWidgetUnderTest(tx));

        final titleFinder = find.text(longTitle);
        expect(titleFinder, findsOneWidget);

        final Text titleWidget = tester.widget<Text>(titleFinder);
        expect(titleWidget.maxLines, equals(2));
        expect(titleWidget.overflow, equals(TextOverflow.ellipsis));

        expect(find.text('Food • 2/7'), findsOneWidget);
        expect(find.text('₹1450.75'), findsOneWidget);
        expect(find.byIcon(Icons.more_vert), findsOneWidget);
      },
    );

    testWidgets('subtitle does not display time of day', (tester) async {
      final tx = Transaction(
        id: 3,
        title: 'Coffee',
        amount: 120.0,
        date: DateTime(2026, 5, 20, 23, 59, 59),
        categoryName: 'Food',
      );

      await tester.pumpWidget(createWidgetUnderTest(tx));

      expect(find.text('Food • 20/5'), findsOneWidget);
      expect(find.textContaining(':59'), findsNothing);
      expect(find.textContaining('23:'), findsNothing);
    });

    testWidgets('long press triggers onLongPress callback', (tester) async {
      bool longPressed = false;
      final tx = Transaction(
        id: 4,
        title: 'Movie Ticket',
        amount: 300.0,
        date: DateTime(2026, 8, 10),
        categoryName: 'Entertainment',
      );

      await tester.pumpWidget(
        createWidgetUnderTest(tx, onLongPress: () => longPressed = true),
      );

      await tester.longPress(find.text('Movie Ticket'));
      await tester.pump();

      expect(longPressed, isTrue);
    });
  });
}
