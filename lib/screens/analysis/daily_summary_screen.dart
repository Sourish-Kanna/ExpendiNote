import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../models/transaction.dart' as txmodel;
import '../../services/analytics_service.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../utils/color_utils.dart';
import '../../utils/icon_utils.dart';
import '../../widgets/analytics/analytics_filter_controls.dart';
import '../../widgets/analytics/daily_spending_chart.dart';
import 'history_screen.dart';

class DailySummaryScreen extends StatefulWidget {
  const DailySummaryScreen({super.key});

  @override
  State<DailySummaryScreen> createState() => _DailySummaryScreenState();
}

class _DailySummaryScreenState extends State<DailySummaryScreen> {
  AnalyticsDateRange _selectedRange = AnalyticsDateRange.currentMonth();
  AnalyticsTransactionFilter _selectedFilter =
      AnalyticsTransactionFilter.includedOnly;
  List<txmodel.Transaction> _spendings = [];
  List<DailySpendingPoint> _dailySpending = [];
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final transactions = await AnalyticsService.loadTransactions(
        range: _selectedRange,
        filter: _selectedFilter,
      );
      final dailyPoints = AnalyticsService.calculateDailySpending(
        transactions: transactions,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      if (!mounted) return;
      setState(() {
        _spendings = transactions;
        _dailySpending = dailyPoints;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load daily analytics.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final totalSpend = _spendings.fold<double>(
      0.0,
      (sum, item) => sum + item.amount,
    );
    final activeDaysCount = _dailySpending
        .where((p) => p.transactionCount > 0)
        .length;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Daily Summary',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        backgroundColor: colorScheme.surface,
        scrolledUnderElevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Text(
                _errorMessage!,
                style: TextStyle(color: colorScheme.error),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadSummary,
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.paddingPage),
                children: [
                  AnalyticsDateRangeSelector(
                    selectedRange: _selectedRange,
                    onRangeChanged: (range) {
                      setState(() => _selectedRange = range);
                      _loadSummary();
                    },
                  ),
                  const SizedBox(height: AppDimensions.spacingSm),
                  AnalyticsTransactionFilterSelector(
                    selectedFilter: _selectedFilter,
                    onFilterChanged: (filter) {
                      setState(() => _selectedFilter = filter);
                      _loadSummary();
                    },
                  ),
                  const SizedBox(height: AppDimensions.spacingMd),
                  Card(
                    elevation: 0,
                    color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppShapes.extraLargeRadius,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 20,
                        horizontal: AppDimensions.paddingPage,
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    'Total Spending',
                                    style: textTheme.labelLarge?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '₹${totalSpend.toStringAsFixed(2)}',
                                    style: textTheme.headlineMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            VerticalDivider(
                              color: colorScheme.primary.withValues(alpha: 0.2),
                              thickness: 2,
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    'Active Days',
                                    style: textTheme.labelLarge?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$activeDaysCount',
                                    style: textTheme.headlineMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spacingMd),
                  DailySpendingChart(points: _dailySpending),
                  const SizedBox(height: AppDimensions.spacingMd),
                  ..._spendings.map((tx) {
                    final dateStr = DateFormat('yyyy-MM-dd').format(tx.date);
                    final catColor = tx.categoryColor != null
                        ? ColorUtils.fromInt(tx.categoryColor)
                        : colorScheme.primary;
                    final catIcon = IconUtils.fromString(tx.categoryIcon);

                    return Padding(
                      padding: const EdgeInsets.only(
                        bottom: AppDimensions.spacingSm,
                      ),
                      child: Card(
                        elevation: 0,
                        color: catColor.withValues(alpha: 0.12),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppShapes.mediumRadius,
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    HistoryScreen(filterDate: dateStr),
                              ),
                            );
                            _loadSummary();
                          },
                          leading: Container(
                            padding: const EdgeInsets.all(
                              AppDimensions.spacingSm,
                            ),
                            decoration: BoxDecoration(
                              color: catColor.withValues(alpha: 0.2),
                              borderRadius: AppShapes.smallRadius,
                            ),
                            child: Icon(catIcon, color: catColor, size: 20),
                          ),
                          title: Text(
                            tx.title,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          subtitle: Text(
                            '${tx.categoryName ?? 'Other'} • ${DateFormat('MMM dd, yyyy').format(tx.date)}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: Text(
                            '₹${tx.amount.toStringAsFixed(2)}',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}
