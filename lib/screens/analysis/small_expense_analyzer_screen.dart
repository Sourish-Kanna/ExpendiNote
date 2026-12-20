import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../services/analytics_service.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../utils/color_utils.dart';
import '../../utils/icon_utils.dart';
import '../../widgets/analytics/analytics_filter_controls.dart';

class SmallExpenseAnalyzerScreen extends StatefulWidget {
  const SmallExpenseAnalyzerScreen({super.key});

  @override
  State<SmallExpenseAnalyzerScreen> createState() =>
      _SmallExpenseAnalyzerScreenState();
}

class _SmallExpenseAnalyzerScreenState
    extends State<SmallExpenseAnalyzerScreen> {
  AnalyticsDateRange _selectedRange = AnalyticsDateRange.currentMonth();
  AnalyticsTransactionFilter _selectedFilter =
      AnalyticsTransactionFilter.includedOnly;
  double _threshold = 100.0;
  bool _isLoading = true;
  SmallExpenseSummary? _summary;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final transactions = await AnalyticsService.loadTransactions(
        range: _selectedRange,
        filter: _selectedFilter,
      );
      if (!mounted) return;
      final summary = AnalyticsService.calculateSmallExpenseSummary(
        transactions: transactions,
        threshold: _threshold,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to calculate small expense summary.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final summary = _summary;

    return Scaffold(
      appBar: AppBar(title: const Text('Small Expense Analyzer')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppDimensions.paddingPage),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnalyticsDateRangeSelector(
                  selectedRange: _selectedRange,
                  onRangeChanged: (range) {
                    setState(() => _selectedRange = range);
                    _loadData();
                  },
                ),
                const SizedBox(height: AppDimensions.spacingSm),
                AnalyticsTransactionFilterSelector(
                  selectedFilter: _selectedFilter,
                  onFilterChanged: (filter) {
                    setState(() => _selectedFilter = filter);
                    _loadData();
                  },
                ),
                const SizedBox(height: AppDimensions.spacingMd),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Expense Threshold: ₹${_threshold.toStringAsFixed(0)}',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Transactions ≤ ₹${_threshold.toStringAsFixed(0)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _threshold,
                  min: 10.0,
                  max: 1000.0,
                  divisions: 99,
                  label: '₹${_threshold.toStringAsFixed(0)}',
                  onChanged: (val) {
                    setState(() => _threshold = val);
                  },
                  onChangeEnd: (_) {
                    _loadData();
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: colorScheme.error),
                    ),
                  )
                : summary == null || summary.qualifyingTransactionCount == 0
                ? Center(
                    child: Text(
                      'No qualifying small expenses below ₹${_threshold.toStringAsFixed(0)}.',
                      style: textTheme.bodyLarge?.copyWith(
                        color: colorScheme.outline,
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(AppDimensions.paddingPage),
                    children: [
                      Card(
                        elevation: 0,
                        color: colorScheme.primaryContainer.withValues(
                          alpha: 0.3,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppShapes.extraLargeRadius,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Text(
                                'Qualifying Spending',
                                style: textTheme.labelLarge?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '₹${summary.qualifyingTotalAmount.toStringAsFixed(2)}',
                                style: textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${summary.qualifyingTransactionCount} transactions (${summary.percentageOfTotalSpending.toStringAsFixed(1)}% of total spending)',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Average: ₹${summary.averageQualifyingAmount.toStringAsFixed(2)} per transaction',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Frequent Small Titles',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...summary.frequentTitles.map(
                        (t) => Card(
                          elevation: 0,
                          color: colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppShapes.mediumRadius,
                          ),
                          child: ListTile(
                            title: Text(t.title),
                            subtitle: Text('${t.count} times'),
                            trailing: Text(
                              '₹${t.totalAmount.toStringAsFixed(2)}',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Category Breakdown',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...summary.categoryBreakdown.map(
                        (cat) => Card(
                          elevation: 0,
                          color: colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppShapes.mediumRadius,
                          ),
                          child: ListTile(
                            leading: Icon(
                              IconUtils.fromString(cat.categoryIcon),
                              color: ColorUtils.fromInt(cat.categoryColor),
                            ),
                            title: Text(cat.categoryName),
                            subtitle: Text(
                              '${cat.transactionCount} txs • ${cat.percentageOfTotal.toStringAsFixed(1)}%',
                            ),
                            trailing: Text(
                              '₹${cat.totalAmount.toStringAsFixed(2)}',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
