import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../models/weekly_report.dart';
import '../../services/weekly_spending_calculator.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../utils/color_utils.dart';
import '../../utils/icon_utils.dart';
import '../../utils/weekly_date_utils.dart';
import '../../widgets/analytics/analytics_filter_controls.dart';

typedef WeeklyReportLoader = Future<WeeklyReport> Function(
  DateTime referenceDate,
);

class WeeklyReportScreen extends StatefulWidget {
  final DateTime? initialReferenceDate;
  final WeeklyReportLoader? reportLoader;

  const WeeklyReportScreen({
    super.key,
    this.initialReferenceDate,
    this.reportLoader,
  });

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  late final DateTime _latestCompletedWeekStart;
  late DateTime _selectedWeekStart;
  AnalyticsTransactionFilter _selectedFilter =
      AnalyticsTransactionFilter.includedOnly;

  bool _isLoading = true;
  String? _errorMessage;
  WeeklyReport? _report;

  @override
  void initState() {
    super.initState();
    _latestCompletedWeekStart = WeeklyDateUtils.getLatestCompletedWeekRange(
      widget.initialReferenceDate,
    ).start;
    _selectedWeekStart = _latestCompletedWeekStart;
    _loadReport();
  }

  bool get _canGoNext => _selectedWeekStart.isBefore(_latestCompletedWeekStart);

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final referenceDate = DateTime(
        _selectedWeekStart.year,
        _selectedWeekStart.month,
        _selectedWeekStart.day + 7,
      );
      final WeeklyReport report;
      if (widget.reportLoader != null) {
        report = await widget.reportLoader!(referenceDate);
      } else {
        report = await WeeklySpendingCalculator.calculateWeeklyReport(
          referenceDate,
          _selectedFilter,
        );
      }
      if (!mounted) return;
      setState(() {
        _report = report;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load weekly report.';
        _isLoading = false;
      });
    }
  }

  void _goToPreviousWeek() {
    setState(() {
      _selectedWeekStart = DateTime(
        _selectedWeekStart.year,
        _selectedWeekStart.month,
        _selectedWeekStart.day - 7,
      );
    });
    _loadReport();
  }

  void _goToNextWeek() {
    if (!_canGoNext) return;
    final next = DateTime(
      _selectedWeekStart.year,
      _selectedWeekStart.month,
      _selectedWeekStart.day + 7,
    );
    if (next.isAfter(_latestCompletedWeekStart)) return;
    setState(() {
      _selectedWeekStart = next;
    });
    _loadReport();
  }

  String _formatWeekRange(DateTime start) {
    final endInclusive = DateTime(start.year, start.month, start.day + 6);
    if (start.year != endInclusive.year) {
      return '${DateFormat('MMM d, y').format(start)} – ${DateFormat('MMM d, y').format(endInclusive)}';
    }
    return '${DateFormat('MMM d').format(start)} – ${DateFormat('MMM d, y').format(endInclusive)}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly Report')),
      body: Column(
        children: [
          _buildWeekNavigator(colorScheme, textTheme),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingPage,
            ),
            child: AnalyticsTransactionFilterSelector(
              selectedFilter: _selectedFilter,
              onFilterChanged: (filter) {
                setState(() => _selectedFilter = filter);
                _loadReport();
              },
            ),
          ),
          const SizedBox(height: AppDimensions.spacingSm),
          Expanded(child: _buildBody(colorScheme, textTheme)),
        ],
      ),
    );
  }

  Widget _buildWeekNavigator(ColorScheme colorScheme, TextTheme textTheme) {
    final isLatest = _selectedWeekStart.isAtSameMomentAs(
      _latestCompletedWeekStart,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.paddingPage,
        AppDimensions.spacingSm,
        AppDimensions.paddingPage,
        AppDimensions.spacingSm,
      ),
      child: Card(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        shape: AppShapes.mediumShape,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.spacingSm,
            vertical: AppDimensions.spacingXs,
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: _isLoading ? null : _goToPreviousWeek,
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Previous week',
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatWeekRange(_selectedWeekStart),
                      textAlign: TextAlign.center,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (isLatest)
                      Text(
                        'Latest completed week',
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: (!_isLoading && _canGoNext) ? _goToNextWeek : null,
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next week',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ColorScheme colorScheme, TextTheme textTheme) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: colorScheme.error),
              const SizedBox(height: AppDimensions.spacingMd),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: AppDimensions.spacingMd),
              FilledButton.tonal(
                onPressed: _loadReport,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final report = _report;
    if (report == null) {
      return const SizedBox.shrink();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.paddingPage,
        AppDimensions.spacingSm,
        AppDimensions.paddingPage,
        AppDimensions.spacingXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSummaryCard(report, colorScheme, textTheme),
          const SizedBox(height: AppDimensions.spacingMd),
          if (report.latestWeekTransactionCount == 0) ...[
            _buildEmptyWeekCard(colorScheme, textTheme),
            const SizedBox(height: AppDimensions.spacingMd),
          ] else ...[
            _buildDailyChartCard(report, colorScheme, textTheme),
            const SizedBox(height: AppDimensions.spacingMd),
            _buildTopCategoriesCard(report, colorScheme, textTheme),
            const SizedBox(height: AppDimensions.spacingMd),
          ],
          if (report.categoryComparisons.isNotEmpty) ...[
            _buildCategoryComparisonsCard(report, colorScheme, textTheme),
            const SizedBox(height: AppDimensions.spacingMd),
          ],
          _buildTwelveWeekTrendCard(report, colorScheme, textTheme),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    WeeklyReport report,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final comparison = _buildComparisonDisplay(report, colorScheme);

    return Card(
      elevation: 0,
      color: colorScheme.primaryContainer.withValues(alpha: 0.45),
      shape: AppShapes.largeShape,
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Spending',
                  style: textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  '${report.latestWeekTransactionCount} '
                  '${report.latestWeekTransactionCount == 1 ? 'entry' : 'entries'}',
                  style: textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.spacingXs),
            Text(
              '₹${report.latestWeekTotal.toStringAsFixed(2)}',
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingSm),
            Row(
              children: [
                Icon(comparison.icon, size: 18, color: comparison.color),
                const SizedBox(width: AppDimensions.spacingXs),
                Expanded(
                  child: Text(
                    comparison.text,
                    style: textTheme.bodyMedium?.copyWith(
                      color: comparison.color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ({IconData icon, Color color, String text}) _buildComparisonDisplay(
    WeeklyReport report,
    ColorScheme colorScheme,
  ) {
    final absDiff = report.absoluteDifference.abs().toStringAsFixed(2);
    switch (report.direction) {
      case SpendingDirection.increased:
        final pct = report.percentageDifference != null
            ? ' (${report.percentageDifference!.toStringAsFixed(1)}%)'
            : '';
        return (
          icon: Icons.trending_up,
          color: colorScheme.error,
          text: '+₹$absDiff$pct vs previous week',
        );
      case SpendingDirection.decreased:
        final pct = report.percentageDifference != null
            ? ' (${report.percentageDifference!.abs().toStringAsFixed(1)}%)'
            : '';
        return (
          icon: Icons.trending_down,
          color: colorScheme.primary,
          text: '-₹$absDiff$pct vs previous week',
        );
      case SpendingDirection.unchanged:
        return (
          icon: Icons.trending_flat,
          color: colorScheme.onSurfaceVariant,
          text: report.latestWeekTotal == 0
              ? 'No spending in either week'
              : 'Unchanged vs previous week',
        );
      case SpendingDirection.startedFromZero:
        return (
          icon: Icons.trending_up,
          color: colorScheme.error,
          text: '+₹$absDiff vs ₹0.00 previous week',
        );
    }
  }

  Widget _buildEmptyWeekCard(ColorScheme colorScheme, TextTheme textTheme) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: AppShapes.mediumShape,
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingLg),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 40,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppDimensions.spacingSm),
            Text(
              'No eligible spending this week',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingXs),
            Text(
              'Try navigating to another completed week.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyChartCard(
    WeeklyReport report,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final daily = report.dailySpending;
    final maxY = daily.fold<double>(
      0.0,
      (max, d) => d.total > max ? d.total : max,
    );
    final effectiveMaxY = maxY > 0 ? maxY * 1.2 : 100.0;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: AppShapes.mediumShape,
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daily Spending',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingMd),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  maxY: effectiveMaxY,
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => colorScheme.inverseSurface,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final item = daily[group.x];
                        final dayLabel = DateFormat('EEE').format(item.date);
                        return BarTooltipItem(
                          '$dayLabel\n₹${item.total.toStringAsFixed(2)}',
                          TextStyle(
                            color: colorScheme.onInverseSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ),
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
                          if (value == 0) {
                            return Text(
                              '₹0',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            );
                          }
                          if (value == meta.max) return const SizedBox.shrink();
                          return Text(
                            _formatCompactCurrency(value),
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
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= daily.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              DateFormat('E').format(daily[idx].date),
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: List.generate(daily.length, (index) {
                    return BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: daily[index].total,
                          color: colorScheme.primary,
                          width: 18,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopCategoriesCard(
    WeeklyReport report,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: AppShapes.mediumShape,
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Top Categories',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingSm),
            ...report.topCategories.map((cat) {
              final share = report.latestWeekTotal > 0
                  ? (cat.total / report.latestWeekTotal) * 100
                  : 0.0;
              final catColor = ColorUtils.fromInt(cat.categoryColor);
              final catIcon = IconUtils.fromString(cat.categoryIcon);

              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppDimensions.spacingXs,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: catColor.withValues(alpha: 0.15),
                      child: Icon(catIcon, size: 18, color: catColor),
                    ),
                    const SizedBox(width: AppDimensions.spacingSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${share.toStringAsFixed(1)}% of total',
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '₹${cat.total.toStringAsFixed(2)}',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryComparisonsCard(
    WeeklyReport report,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: AppShapes.mediumShape,
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Category Comparisons',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingSm),
            ...report.categoryComparisons.map((comp) {
              final catColor = ColorUtils.fromInt(comp.categoryColor);
              final catIcon = IconUtils.fromString(comp.categoryIcon);
              final delta = _buildCategoryDeltaText(comp, colorScheme);

              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppDimensions.spacingXs,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: catColor.withValues(alpha: 0.15),
                      child: Icon(catIcon, size: 16, color: catColor),
                    ),
                    const SizedBox(width: AppDimensions.spacingSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            comp.categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '₹${comp.latestTotal.toStringAsFixed(2)} '
                            '(prev ₹${comp.previousTotal.toStringAsFixed(2)})',
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      delta.text,
                      style: textTheme.labelMedium?.copyWith(
                        color: delta.color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  ({String text, Color color}) _buildCategoryDeltaText(
    CategoryComparison comp,
    ColorScheme colorScheme,
  ) {
    final absDiff = comp.absoluteDifference.abs().toStringAsFixed(2);
    switch (comp.direction) {
      case SpendingDirection.startedFromZero:
        return (text: 'New (+₹$absDiff)', color: colorScheme.error);
      case SpendingDirection.increased:
        final pct = comp.percentageDifference != null
            ? ' (+${comp.percentageDifference!.toStringAsFixed(0)}%)'
            : '';
        return (text: '+₹$absDiff$pct', color: colorScheme.error);
      case SpendingDirection.decreased:
        final pct = comp.percentageDifference != null
            ? ' (-${comp.percentageDifference!.abs().toStringAsFixed(0)}%)'
            : '';
        return (text: '-₹$absDiff$pct', color: colorScheme.primary);
      case SpendingDirection.unchanged:
        return (text: '₹0.00', color: colorScheme.onSurfaceVariant);
    }
  }

  Widget _buildTwelveWeekTrendCard(
    WeeklyReport report,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final trend = report.twelveWeekTrend;
    if (trend.isEmpty) return const SizedBox.shrink();

    final maxY = trend.fold<double>(
      0.0,
      (max, item) => item.totalSpending > max ? item.totalSpending : max,
    );
    final effectiveMaxY = maxY > 0 ? maxY * 1.2 : 100.0;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: AppShapes.mediumShape,
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '12-Week Trend',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingMd),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: effectiveMaxY,
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => colorScheme.inverseSurface,
                      getTooltipItems: (spots) {
                        return spots.map((spot) {
                          final item = trend[spot.x.toInt()];
                          final label = DateFormat('MMM d')
                              .format(item.startDate);
                          return LineTooltipItem(
                            'Wk $label\n₹${item.totalSpending.toStringAsFixed(2)}',
                            TextStyle(
                              color: colorScheme.onInverseSurface,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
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
                          if (value == 0) {
                            return Text(
                              '₹0',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            );
                          }
                          if (value == meta.max) return const SizedBox.shrink();
                          return Text(
                            _formatCompactCurrency(value),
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
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= trend.length) {
                            return const SizedBox.shrink();
                          }
                          // Show every 3rd week label + the last week to avoid crowding
                          if (idx % 3 != 0 && idx != trend.length - 1) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              DateFormat('M/d').format(trend[idx].startDate),
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: List.generate(
                        trend.length,
                        (i) => FlSpot(i.toDouble(), trend[i].totalSpending),
                      ),
                      isCurved: false,
                      color: colorScheme.primary,
                      barWidth: 2.5,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) =>
                            FlDotCirclePainter(
                              radius: 3.5,
                              color: colorScheme.primary,
                              strokeWidth: 1.5,
                              strokeColor: colorScheme.surface,
                            ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: colorScheme.primary.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCompactCurrency(double value) {
    if (value >= 1000) {
      return '₹${(value / 1000).toStringAsFixed(1)}k';
    }
    return '₹${value.toStringAsFixed(0)}';
  }
}
