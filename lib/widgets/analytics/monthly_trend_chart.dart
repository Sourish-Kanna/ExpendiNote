import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';

/// Reusable monthly spending trend bar chart powered by `fl_chart`.
class MonthlyTrendChart extends StatelessWidget {
  final List<MonthlyTrendPoint> points;
  final bool isLoading;
  final String currencySymbol;
  final ValueChanged<MonthlyTrendPoint>? onMonthTap;

  const MonthlyTrendChart({
    super.key,
    required this.points,
    this.isLoading = false,
    this.currencySymbol = '₹',
    this.onMonthTap,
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
              'Monthly Spending Trend',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingMd),
            if (isLoading)
              const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (points.isEmpty || points.every((p) => p.totalAmount == 0))
              SizedBox(
                height: 140,
                child: Center(
                  child: Text(
                    'No monthly spending data for this period.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              _buildChart(context, colorScheme, textTheme),
          ],
        ),
      ),
    );
  }

  Widget _buildChart(
    BuildContext context,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final maxVal = points.fold<double>(
      0.0,
      (prev, p) => p.totalAmount > prev ? p.totalAmount : prev,
    );
    final maxY = maxVal > 0 ? maxVal * 1.2 : 100.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: maxY / 4,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    getTitlesWidget: (value, meta) {
                      if (value == 0) return const SizedBox.shrink();
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _compactAmount(value),
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 32,
                    getTitlesWidget: (value, meta) {
                      final idx = value.toInt();
                      if (idx < 0 || idx >= points.length) {
                        return const SizedBox.shrink();
                      }
                      final pt = points[idx];
                      final label = DateFormat('MMM')
                          .format(DateTime(pt.year, pt.month, 1));
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          pt.isPartialMonth ? '$label*' : label,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchCallback: (event, response) {
                  if (event is FlTapUpEvent &&
                      response != null &&
                      response.spot != null) {
                    final idx = response.spot!.touchedBarGroupIndex;
                    if (idx >= 0 && idx < points.length) {
                      onMonthTap?.call(points[idx]);
                    }
                  }
                },
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final pt = points[group.x];
                    final monthLabel = DateFormat('MMM yyyy')
                        .format(DateTime(pt.year, pt.month, 1));
                    final subtitle = pt.isPartialMonth
                        ? 'Month-to-date'
                        : (pt.hasValidComparison && pt.percentageChange != null
                              ? '${pt.percentageChange! >= 0 ? '+' : ''}${pt.percentageChange!.toStringAsFixed(1)}% vs prev'
                              : '');
                    return BarTooltipItem(
                      '$monthLabel\n$currencySymbol${pt.totalAmount.toStringAsFixed(2)}'
                      '${subtitle.isNotEmpty ? '\n$subtitle' : ''}',
                      TextStyle(
                        color: colorScheme.onInverseSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
              barGroups: List.generate(points.length, (index) {
                final pt = points[index];
                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: pt.totalAmount,
                      width: points.length <= 3 ? 28 : 18,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                      color: pt.isPartialMonth
                          ? colorScheme.primary.withValues(alpha: 0.55)
                          : colorScheme.primary,
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
        if (points.any((p) => p.isPartialMonth)) ...[
          const SizedBox(height: AppDimensions.spacingSm),
          Text(
            '* Current month-to-date (partial month)',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  String _compactAmount(double value) {
    if (value >= 10000000) {
      return '$currencySymbol${(value / 10000000).toStringAsFixed(0)}Cr';
    }
    if (value >= 100000) {
      return '$currencySymbol${(value / 100000).toStringAsFixed(0)}L';
    }
    if (value >= 1000) {
      return '$currencySymbol${(value / 1000).toStringAsFixed(0)}k';
    }
    return '$currencySymbol${value.toStringAsFixed(0)}';
  }
}
