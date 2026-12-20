import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../utils/color_utils.dart';

/// Reusable category distribution donut chart powered by `fl_chart`.
class CategoryDonutChart extends StatefulWidget {
  final List<CategoryBreakdownItem> categories;
  final bool isLoading;
  final String currencySymbol;
  final ValueChanged<CategoryBreakdownItem>? onCategoryTap;

  const CategoryDonutChart({
    super.key,
    required this.categories,
    this.isLoading = false,
    this.currencySymbol = '₹',
    this.onCategoryTap,
  });

  @override
  State<CategoryDonutChart> createState() => _CategoryDonutChartState();
}

class _CategoryDonutChartState extends State<CategoryDonutChart> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final nonZero = widget.categories.where((c) => c.totalAmount > 0).toList();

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
              'Category Distribution',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingMd),
            if (widget.isLoading)
              const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (nonZero.isEmpty)
              SizedBox(
                height: 120,
                child: Center(
                  child: Text(
                    'No category distribution data for this period.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              _buildDonutAndLegend(context, nonZero, colorScheme, textTheme),
          ],
        ),
      ),
    );
  }

  Widget _buildDonutAndLegend(
    BuildContext context,
    List<CategoryBreakdownItem> items,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final fallbackPalette = [
      colorScheme.primary,
      colorScheme.secondary,
      colorScheme.tertiary,
      colorScheme.error,
    ];

    return Column(
      children: [
        SizedBox(
          height: 190,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 44,
              sectionsSpace: 2,
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  setState(() {
                    if (!event.isInterestedForInteractions ||
                        response == null ||
                        response.touchedSection == null) {
                      _touchedIndex = -1;
                      return;
                    }
                    _touchedIndex =
                        response.touchedSection!.touchedSectionIndex;
                  });
                  if (event is FlTapUpEvent &&
                      response != null &&
                      response.touchedSection != null) {
                    final idx = response.touchedSection!.touchedSectionIndex;
                    if (idx >= 0 && idx < items.length) {
                      widget.onCategoryTap?.call(items[idx]);
                    }
                  }
                },
              ),
              sections: List.generate(items.length, (index) {
                final item = items[index];
                final isTouched = index == _touchedIndex;
                final color = item.categoryColor != null
                    ? ColorUtils.fromInt(item.categoryColor)
                    : fallbackPalette[index % fallbackPalette.length];
                return PieChartSectionData(
                  value: item.totalAmount,
                  color: color,
                  radius: isTouched ? 54 : 46,
                  title: item.percentageOfTotal >= 8
                      ? '${item.percentageOfTotal.toStringAsFixed(0)}%'
                      : '',
                  titleStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: AppDimensions.spacingMd),
        for (var i = 0; i < items.length; i++) ...[
          InkWell(
            onTap: () => widget.onCategoryTap?.call(items[i]),
            borderRadius: AppShapes.smallRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: _LegendRow(
                item: items[i],
                color: items[i].categoryColor != null
                    ? ColorUtils.fromInt(items[i].categoryColor)
                    : fallbackPalette[i % fallbackPalette.length],
                currencySymbol: widget.currencySymbol,
              ),
            ),
          ),
          if (i < items.length - 1)
            const SizedBox(height: AppDimensions.spacingXs),
        ],
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  final CategoryBreakdownItem item;
  final Color color;
  final String currencySymbol;

  const _LegendRow({
    required this.item,
    required this.color,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: AppDimensions.spacingSm),
        Expanded(
          child: Text(
            item.categoryName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium,
          ),
        ),
        Text(
          '${item.percentageOfTotal.toStringAsFixed(1)}%',
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppDimensions.spacingSm),
        Text(
          '$currencySymbol${item.totalAmount.toStringAsFixed(2)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
