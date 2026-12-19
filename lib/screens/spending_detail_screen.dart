import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/transaction.dart' as txmodel;
import '../repositories/transaction_repository.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_shapes.dart';
import '../utils/color_utils.dart';
import '../utils/icon_utils.dart';
import 'add_spending_screen.dart';

class SpendingDetailScreen extends StatefulWidget {
  final txmodel.Transaction transaction;
  const SpendingDetailScreen({super.key, required this.transaction});

  @override
  State<SpendingDetailScreen> createState() => _SpendingDetailScreenState();
}

class _SpendingDetailScreenState extends State<SpendingDetailScreen> {
  late txmodel.Transaction _currentSpending;
  late Future<Map<String, dynamic>> _insightsFuture;

  @override
  void initState() {
    super.initState();
    _currentSpending = widget.transaction;
    _insightsFuture = _fetchInsights();
  }

  Future<Map<String, dynamic>> _fetchInsights() async {
    final txDate = _currentSpending.date;
    final startDate = DateTime(txDate.year, txDate.month, 1);
    final endDate = txDate.month == 12
        ? DateTime(txDate.year + 1, 1, 1)
        : DateTime(txDate.year, txDate.month + 1, 1);
    final categoryId = _currentSpending.categoryId;

    final spending = await TransactionRepository.getCategoryMonthlySpending(
      categoryId: categoryId,
      startDate: startDate,
      endDate: endDate,
    );
    final count =
        await TransactionRepository.getCategoryMonthlyTransactionCount(
          categoryId: categoryId,
          startDate: startDate,
          endDate: endDate,
        );

    final share = spending > 0
        ? (_currentSpending.amount / spending) * 100
        : 0.0;
    return {
      'spending': spending,
      'count': count,
      'share': share > 100 ? 100.0 : share,
    };
  }

  void _reloadInsights() {
    setState(() {
      _insightsFuture = _fetchInsights();
    });
  }

  void _confirmDelete() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Spending?'),
        content: const Text('Are you sure you want to delete this entry?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);

              await TransactionRepository.deleteTransaction(
                _currentSpending.id!,
              );

              if (mounted) {
                Navigator.pop(context, true);
              }
            },
            child: Text(
              'Delete',
              style: textTheme.labelLarge?.copyWith(color: colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final categoryColor = _currentSpending.categoryColor == null
        ? colorScheme.primary
        : ColorUtils.fromInt(_currentSpending.categoryColor);
    final amountColor = _amountColorFor(categoryColor, theme.brightness);
    final catIcon = IconUtils.fromString(_currentSpending.categoryIcon);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Details',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        backgroundColor: colorScheme.surface,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      AddSpendingScreen(transaction: _currentSpending),
                ),
              );
              if (result == true) {
                final updated = await TransactionRepository.getById(
                  _currentSpending.id!,
                );
                if (updated != null) {
                  setState(() => _currentSpending = updated);
                  _reloadInsights();
                }
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            color: colorScheme.error,
            onPressed: _confirmDelete,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingPage,
          vertical: AppDimensions.paddingCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              key: const ValueKey('spending-detail-amount-card'),
              elevation: 0,
              color: categoryColor.withValues(alpha: 0.12),
              shape: RoundedRectangleBorder(
                borderRadius: AppShapes.extraLargeRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppDimensions.spacingLg,
                  horizontal: AppDimensions.paddingPage,
                ),
                child: Column(
                  children: [
                    Text(
                      _currentSpending.categoryName ?? 'Other',
                      style: textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppDimensions.spacingSm),
                    Text(
                      '₹${_currentSpending.amount.toStringAsFixed(2)}',
                      style: textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: amountColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: AppDimensions.spacingMd),

            Card(
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(
                borderRadius: AppShapes.largeRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.paddingPage),
                child: Column(
                  children: [
                    _buildDetailItem(
                      context: context,
                      icon: catIcon,
                      label: 'Category',
                      value: _currentSpending.categoryName ?? 'Other',
                      iconColor: categoryColor,
                      iconContainerColor: categoryColor.withValues(alpha: 0.15),
                    ),
                    const SizedBox(height: AppDimensions.spacingMd),
                    const Divider(height: 1),
                    const SizedBox(height: AppDimensions.spacingMd),
                    _buildDetailItem(
                      context: context,
                      icon: Icons.calendar_today,
                      label: 'Date',
                      value: DateFormat('EEEE, MMM dd, yyyy')
                          .format(_currentSpending.date),
                      iconColor: categoryColor,
                      iconContainerColor: categoryColor.withValues(alpha: 0.15),
                    ),
                    const SizedBox(height: AppDimensions.spacingMd),
                    const Divider(height: 1),
                    const SizedBox(height: AppDimensions.spacingMd),
                    _buildDetailItem(
                      context: context,
                      icon: Icons.analytics,
                      label: 'Spending Analysis',
                      value: _currentSpending.includeInSpendingAnalysis
                          ? 'Included'
                          : 'Excluded',
                      iconColor: categoryColor,
                      iconContainerColor: categoryColor.withValues(alpha: 0.15),
                    ),

                    if (_currentSpending.description != null &&
                        _currentSpending.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppDimensions.spacingMd),
                      const Divider(height: 1),
                      const SizedBox(height: AppDimensions.spacingMd),
                      _buildDetailItem(
                        context: context,
                        icon: Icons.description,
                        label: 'Description',
                        value: _currentSpending.description!,
                        iconColor: categoryColor,
                        iconContainerColor: categoryColor.withValues(
                          alpha: 0.15,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: AppDimensions.spacingMd),

            Card(
              key: const ValueKey('spending-detail-insights-card'),
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(
                borderRadius: AppShapes.largeRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.paddingPage),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Category Insights',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spacingMd),
                    const Divider(height: 1),
                    const SizedBox(height: AppDimensions.spacingMd),
                    FutureBuilder<Map<String, dynamic>>(
                      future: _insightsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const SizedBox.shrink();
                        }
                        final data =
                            snapshot.data ??
                            {'spending': 0.0, 'count': 0, 'share': 0.0};
                        final spending = data['spending'] as double;
                        final count = data['count'] as int;
                        final share = data['share'] as double;

                        return Column(
                          key: const ValueKey(
                            'spending-detail-insights-content',
                          ),
                          children: [
                            _buildInsightItem(
                              context: context,
                              label: 'Category spending this month',
                              value: '₹${spending.toStringAsFixed(2)}',
                            ),
                            const SizedBox(height: AppDimensions.spacingMd),
                            const Divider(height: 1),
                            const SizedBox(height: AppDimensions.spacingMd),
                            _buildInsightItem(
                              context: context,
                              label: 'Transactions this month',
                              value: '$count',
                            ),
                            const SizedBox(height: AppDimensions.spacingMd),
                            const Divider(height: 1),
                            const SizedBox(height: AppDimensions.spacingMd),
                            _buildInsightItem(
                              context: context,
                              label: "This transaction's share",
                              value: '${share.toStringAsFixed(1)}%',
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.spacingMd),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    String? value,
    Widget? customValueWidget,
    Color? iconColor,
    Color? iconContainerColor,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(AppDimensions.spacingSm),
          decoration: BoxDecoration(
            color:
                iconContainerColor ??
                colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: AppShapes.smallRadius,
          ),
          child: Icon(
            icon,
            color: iconColor ?? colorScheme.onSurfaceVariant,
            size: 20,
          ),
        ),
        const SizedBox(width: AppDimensions.spacingMd),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppDimensions.spacingXs),
              if (customValueWidget != null)
                customValueWidget
              else
                Text(
                  value ?? '',
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInsightItem({
    required BuildContext context,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppDimensions.spacingMd),
        Text(
          value,
          style: textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Color _amountColorFor(Color categoryColor, Brightness brightness) {
    final categoryHsl = HSLColor.fromColor(categoryColor);
    final lightness = brightness == Brightness.light ? 0.32 : 0.78;
    return categoryHsl.withLightness(lightness).toColor();
  }
}
