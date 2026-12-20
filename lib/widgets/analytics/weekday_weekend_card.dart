import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';

/// Reusable widget for comparing Weekday vs Weekend spending metrics.
class WeekdayWeekendCard extends StatelessWidget {
  final WeekdayWeekendComparison comparison;
  final String currencySymbol;

  const WeekdayWeekendCard({
    super.key,
    required this.comparison,
    this.currencySymbol = '₹',
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      shape: RoundedRectangleBorder(borderRadius: AppShapes.largeRadius),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingPage),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Weekday vs Weekend Spending',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingMd),
            Row(
              children: [
                Expanded(
                  child: _buildColumn(
                    context,
                    title: 'Weekdays (Mon–Fri)',
                    total: comparison.weekdayTotal,
                    avgPerDay: comparison.weekdayAveragePerDay,
                    percentage: comparison.weekdayPercentage,
                    count: comparison.weekdayTransactionCount,
                    colorScheme: colorScheme,
                    textTheme: textTheme,
                  ),
                ),
                const SizedBox(width: AppDimensions.spacingMd),
                Expanded(
                  child: _buildColumn(
                    context,
                    title: 'Weekends (Sat–Sun)',
                    total: comparison.weekendTotal,
                    avgPerDay: comparison.weekendAveragePerDay,
                    percentage: comparison.weekendPercentage,
                    count: comparison.weekendTransactionCount,
                    colorScheme: colorScheme,
                    textTheme: textTheme,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColumn(
    BuildContext context, {
    required String title,
    required double total,
    required double avgPerDay,
    required double percentage,
    required int count,
    required ColorScheme colorScheme,
    required TextTheme textTheme,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: AppShapes.mediumRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$currencySymbol${total.toStringAsFixed(2)}',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '${percentage.toStringAsFixed(1)}% of total • $count txs',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Avg: $currencySymbol${avgPerDay.toStringAsFixed(2)}/day',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
