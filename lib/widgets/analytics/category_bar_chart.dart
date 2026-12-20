import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../utils/color_utils.dart';

/// Reusable horizontal category spending bar chart.
class CategoryBarChart extends StatelessWidget {
  final List<CategoryBreakdownItem> categories;
  final bool isLoading;
  final String currencySymbol;
  final ValueChanged<CategoryBreakdownItem>? onCategoryTap;

  const CategoryBarChart({
    super.key,
    required this.categories,
    this.isLoading = false,
    this.currencySymbol = '₹',
    this.onCategoryTap,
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
              'Category Spending',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingMd),
            if (isLoading)
              const SizedBox(
                height: 140,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (categories.isEmpty)
              SizedBox(
                height: 100,
                child: Center(
                  child: Text(
                    'No category spending data for this period.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              _buildBars(context, colorScheme, textTheme),
          ],
        ),
      ),
    );
  }

  Widget _buildBars(
    BuildContext context,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final maxAmount = categories.fold<double>(
      0.0,
      (prev, item) => item.totalAmount > prev ? item.totalAmount : prev,
    );

    return Column(
      children: [
        for (var i = 0; i < categories.length; i++) ...[
          InkWell(
            onTap: () => onCategoryTap?.call(categories[i]),
            borderRadius: AppShapes.smallRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: _CategoryBarRow(
                item: categories[i],
                maxAmount: maxAmount,
                currencySymbol: currencySymbol,
              ),
            ),
          ),
          if (i < categories.length - 1)
            const SizedBox(height: AppDimensions.spacingSm),
        ],
      ],
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  final CategoryBreakdownItem item;
  final double maxAmount;
  final String currencySymbol;

  const _CategoryBarRow({
    required this.item,
    required this.maxAmount,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final barColor = ColorUtils.fromInt(item.categoryColor);
    final ratio = maxAmount > 0
        ? (item.totalAmount / maxAmount).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.categoryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppDimensions.spacingSm),
            Text(
              '$currencySymbol${item.totalAmount.toStringAsFixed(2)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.spacingXs),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 10,
            backgroundColor: colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
