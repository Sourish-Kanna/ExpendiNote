// import 'package:expend_note/utils/color_utils.dart';
// import 'package:expend_note/utils/icon_utils.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
// import '../../models/transaction.dart' as txmodel;
import '../../services/analytics_service.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../widgets/analytics/analytics_filter_controls.dart';
import '../../widgets/analytics/category_donut_chart.dart';
import '../../widgets/analytics/daily_spending_chart.dart';
import '../../widgets/analytics/monthly_trend_chart.dart';
import '../../widgets/analytics/weekday_weekend_card.dart';
import 'history_screen.dart';
import 'monthly_summary_screen.dart';
import 'small_expense_analyzer_screen.dart';
import 'weekly_report_screen.dart';

class UnifiedSummaryScreen extends StatefulWidget {
  final ValueNotifier<int> refreshNotifier;
  const UnifiedSummaryScreen({super.key, required this.refreshNotifier});

  @override
  State<UnifiedSummaryScreen> createState() => _UnifiedSummaryScreenState();
}

class _UnifiedSummaryScreenState extends State<UnifiedSummaryScreen> {
  // List<txmodel.Transaction> _allSpendings = [];
  AnalyticsDateRange _selectedRange = AnalyticsDateRange.currentMonth();
  AnalyticsTransactionFilter _selectedFilter = AnalyticsTransactionFilter.includedOnly;
  SpendingOverviewMetrics? _overview;
  List<CategoryBreakdownItem> _categoryBreakdown = const [];
  List<MonthlyTrendPoint> _monthlyTrends = const [];
  List<DailySpendingPoint> _dailySpending = const [];
  WeekdayWeekendComparison? _weekdayWeekend;
  List<AnalyticsInsight> _insights = [];
  bool _isLoading = true;
  String? _errorMessage;

  bool get _showDailyChart {
    if (_selectedRange.preset == AnalyticsDateRangePreset.thisMonth ||
        _selectedRange.preset == AnalyticsDateRangePreset.lastMonth) {
      return true;
    }
    if (_selectedRange.preset == AnalyticsDateRangePreset.custom && _selectedRange.dayCount <= 31) {
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    widget.refreshNotifier.addListener(_loadData);
  }

  @override
  void dispose() {
    widget.refreshNotifier.removeListener(_loadData);
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await AnalyticsService.loadTransactions(range: _selectedRange, filter: _selectedFilter);
      if (!mounted) return;
      final overview = AnalyticsService.calculateOverviewMetrics(
        transactions: data,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      final categories = AnalyticsService.calculateCategoryBreakdown(
        transactions: data,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      final monthlyTrends = AnalyticsService.calculateMonthlyTrends(
        transactions: data,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      final dailySpending = AnalyticsService.calculateDailySpending(
        transactions: data,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      final weekdayWeekend = AnalyticsService.calculateWeekdayWeekendComparison(
        transactions: data,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      final insights = AnalyticsService.generateInsights(
        overview: overview,
        categoryBreakdown: categories,
        monthlyTrends: monthlyTrends,
        weekdayWeekend: weekdayWeekend,
        filter: _selectedFilter,
        currencySymbol: '₹',
      );
      setState(() {
        // _allSpendings = data;
        _overview = overview;
        _categoryBreakdown = categories;
        _monthlyTrends = monthlyTrends;
        _dailySpending = dailySpending;
        _weekdayWeekend = weekdayWeekend;
        _insights = insights;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load analytics data.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final overview = _overview;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text('Analysis', style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        backgroundColor: colorScheme.surface,
        scrolledUnderElevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.paddingPage),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_errorMessage!, style: textTheme.bodyLarge?.copyWith(color: colorScheme.error)),
                    const SizedBox(height: AppDimensions.spacingMd),
                    FilledButton(onPressed: _loadData, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  // Analytics Filter Controls
                  AnalyticsFilterBar(
                    selectedRange: _selectedRange,
                    onRangeChanged: (range) {
                      setState(() => _selectedRange = range);
                      _loadData();
                    },
                    selectedFilter: _selectedFilter,
                    onFilterChanged: (filter) {
                      setState(() => _selectedFilter = filter);
                      _loadData();
                    },
                  ),
                  const SizedBox(height: AppDimensions.spacingMd),

                  // Overview Primary Metric Card
                  Card(
                    elevation: 0,
                    color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(borderRadius: AppShapes.extraLargeRadius),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      'Total Spending',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: colorScheme.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '₹${(overview?.totalAmount ?? 0.0).toStringAsFixed(2)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                height: 40,
                                width: 1,
                                color: colorScheme.primary.withValues(alpha: 0.2),
                                margin: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      'Total Entries',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: colorScheme.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${overview?.transactionCount ?? 0}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (overview != null && overview.transactionCount > 0) ...[
                            const SizedBox(height: AppDimensions.spacingMd),
                            Wrap(
                              spacing: AppDimensions.spacingMd,
                              runSpacing: AppDimensions.spacingSm,
                              alignment: WrapAlignment.center,
                              children: [
                                _MetricChip(
                                  label: 'Avg / Tx',
                                  value: '₹${overview.averageTransactionAmount.toStringAsFixed(2)}',
                                ),
                                _MetricChip(
                                  label: 'Min',
                                  value: '₹${overview.minTransactionAmount.toStringAsFixed(2)}',
                                ),
                                _MetricChip(
                                  label: 'Max',
                                  value: '₹${overview.maxTransactionAmount.toStringAsFixed(2)}',
                                ),
                                if (overview.totalDays > 0)
                                  _MetricChip(
                                    label: 'Avg / Day',
                                    value: '₹${overview.averagePerDay.toStringAsFixed(2)}',
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Insights Card
                  if (_insights.isNotEmpty) ...[
                    Card(
                      elevation: 0,
                      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(borderRadius: AppShapes.largeRadius),
                      child: Padding(
                        padding: const EdgeInsets.all(AppDimensions.paddingPage),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.lightbulb, color: colorScheme.primary),
                                const SizedBox(width: AppDimensions.spacingSm),
                                Expanded(
                                  child: Text(
                                    'Spending Insights',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppDimensions.spacingMd),
                            ..._insights.map(
                              (insight) => Padding(
                                padding: const EdgeInsets.only(bottom: AppDimensions.spacingSm),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.chevron_right, color: colorScheme.primary, size: 20),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        insight.message,
                                        style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Analytics Charts (Daily Activity or Monthly Trend based on selected range)
                  if (_showDailyChart) ...[
                    DailySpendingChart(points: _dailySpending, isLoading: _isLoading),
                    const SizedBox(height: 16),
                  ] else ...[
                    MonthlyTrendChart(
                      points: _monthlyTrends,
                      onMonthTap: (pt) async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => HistoryScreen(
                              filterMonth: DateFormat('MMM yyyy').format(DateTime(pt.year, pt.month, 1)),
                              dateRange: AnalyticsDateRange.custom(
                                startInclusive: pt.rangeStart,
                                endInclusive: pt.rangeEndExclusive.subtract(const Duration(days: 1)),
                              ),
                              transactionFilter: _selectedFilter,
                            ),
                          ),
                        );
                        _loadData();
                      },
                    ),
                    const SizedBox(height: 16),
                  ],

                  // // Category Charts
                  // CategoryBarChart(
                  //   categories: _categoryBreakdown,
                  //   onCategoryTap: (cat) async {
                  //     await Navigator.push(
                  //       context,
                  //       MaterialPageRoute(
                  //         builder: (context) => HistoryScreen(
                  //           filterCategory: cat.categoryName,
                  //           dateRange: _selectedRange,
                  //           transactionFilter: _selectedFilter,
                  //         ),
                  //       ),
                  //     );
                  //     _loadData();
                  //   },
                  // ),
                  // const SizedBox(height: 16),
                  CategoryDonutChart(
                    categories: _categoryBreakdown,
                    onCategoryTap: (cat) async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => HistoryScreen(
                            filterCategory: cat.categoryName,
                            dateRange: _selectedRange,
                            transactionFilter: _selectedFilter,
                          ),
                        ),
                      );
                      _loadData();
                    },
                  ),
                  // Category Donut Chart
                  const SizedBox(height: 16),

                  // Weekday Weekend Comparison
                  if (_weekdayWeekend != null) ...[
                    WeekdayWeekendCard(comparison: _weekdayWeekend!),
                    const SizedBox(height: AppDimensions.spacingMd),
                  ],

                  //  Small Expense Analytics Options
                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerLow,
                    shape: AppShapes.largeShape,
                    child: ListTile(
                      leading: Icon(Icons.savings, color: colorScheme.primary),
                      title: const Text('Small Expense Analyzer'),
                      subtitle: const Text('Analyze qualifying small transactions & thresholds'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const SmallExpenseAnalyzerScreen()),
                        );
                        _loadData();
                      },
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spacingMd),

                  // Weekly Report
                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerLow,
                    shape: AppShapes.largeShape,
                    child: ListTile(
                      leading: Icon(Icons.date_range, color: colorScheme.primary),
                      title: const Text('Weekly Report'),
                      subtitle: const Text('Completed weeks, category trends & 12-week history'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const WeeklyReportScreen()),
                        );
                        _loadData();
                      },
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spacingMd),

                  // _buildSectionHeader(context, 'Categories', () async {
                  //   await Navigator.push(
                  //     context,
                  //     MaterialPageRoute(builder: (context) => const CategorySummaryScreen()),
                  //   );
                  //   _loadData();
                  // }),
                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerLow,
                    shape: AppShapes.largeShape,
                    child: ListTile(
                      leading: Icon(Icons.calendar_month, color: colorScheme.primary),
                      title: const Text('Monthly Trends'),
                      subtitle: const Text('View historical monthly spending patterns'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const MonthlySummaryScreen()),
                        );
                        _loadData();
                      },
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spacingMd),

                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerLow,
                    shape: AppShapes.largeShape,
                    child: ListTile(
                      leading: Icon(Icons.today, color: colorScheme.primary),
                      title: const Text('Daily Activity'),
                      subtitle: const Text('View day-by-day transaction breakdown'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (context) => const HistoryScreen()));
                        _loadData();
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;

  const _MetricChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.spacingSm, vertical: AppDimensions.spacingXs),
      decoration: BoxDecoration(color: colorScheme.surface.withValues(alpha: 0.7), borderRadius: AppShapes.smallRadius),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
