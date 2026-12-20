import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';

/// Reusable daily spending bar chart powered by `fl_chart`.
class DailySpendingChart extends StatelessWidget {
  final List<DailySpendingPoint> points;
  final bool isLoading;
  final String currencySymbol;

  const DailySpendingChart({
    super.key,
    required this.points,
    this.isLoading = false,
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
              'Daily Spending Activity',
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
                    'No daily spending data for this period.',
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

    return SizedBox(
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
                reservedSize: 42,
                getTitlesWidget: (value, meta) {
                  if (value == 0 || value == maxY) {
                    return const SizedBox.shrink();
                  }
                  return Text(
                    '$currencySymbol${value.toInt()}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= points.length) {
                    return const SizedBox.shrink();
                  }
                  final step = (points.length / 5).ceil();
                  if (idx % step != 0 && idx != points.length - 1) {
                    return const SizedBox.shrink();
                  }
                  final pt = points[idx];
                  final label = DateFormat('MMM d').format(pt.date);
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      label,
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: points.asMap().entries.map((entry) {
            final idx = entry.key;
            final pt = entry.value;
            final isHighlight = pt.totalAmount > 0;
            return BarChartGroupData(
              x: idx,
              barRods: [
                BarChartRodData(
                  toY: pt.totalAmount,
                  color: isHighlight
                      ? colorScheme.primary
                      : colorScheme.outlineVariant.withValues(alpha: 0.3),
                  width: points.length > 20 ? 6 : 12,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
