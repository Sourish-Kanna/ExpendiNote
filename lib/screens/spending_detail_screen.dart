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

  @override
  void initState() {
    super.initState();
    _currentSpending = widget.transaction;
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
                      ),
                    ],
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
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: AppShapes.smallRadius,
          ),
          child: Icon(icon, color: colorScheme.onSurfaceVariant, size: 20),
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

  Color _amountColorFor(Color categoryColor, Brightness brightness) {
    final categoryHsl = HSLColor.fromColor(categoryColor);
    final lightness = brightness == Brightness.light ? 0.32 : 0.78;
    return categoryHsl.withLightness(lightness).toColor();
  }
}
