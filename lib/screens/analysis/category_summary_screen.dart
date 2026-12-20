import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../services/analytics_service.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../utils/color_utils.dart';
import '../../utils/icon_utils.dart';
import '../../widgets/analytics/analytics_filter_controls.dart';
import 'history_screen.dart';

class CategorySummaryScreen extends StatefulWidget {
  const CategorySummaryScreen({super.key});

  @override
  State<CategorySummaryScreen> createState() => _CategorySummaryScreenState();
}

class _CategorySummaryScreenState extends State<CategorySummaryScreen> {
  AnalyticsDateRange _selectedRange = AnalyticsDateRange.currentMonth();
  AnalyticsTransactionFilter _selectedFilter =
      AnalyticsTransactionFilter.includedOnly;
  List<CategoryBreakdownItem> _categories = [];
  bool _isLoading = true;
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
      final categories = AnalyticsService.calculateCategoryBreakdown(
        transactions: transactions,
        range: _selectedRange,
        filter: _selectedFilter,
      );
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load category breakdown.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final grandTotal = _categories.fold<double>(
      0.0,
      (sum, c) => sum + c.totalAmount,
    );

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Category Spending',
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
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.paddingPage),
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
                                    'Total Category Spending',
                                    style: textTheme.labelLarge?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '₹${grandTotal.toStringAsFixed(2)}',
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
                                    'Categories',
                                    style: textTheme.labelLarge?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${_categories.length}',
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
                  _categories.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(40),
                            child: Text(
                              'No category data for this period.',
                              style: textTheme.bodyLarge?.copyWith(
                                color: colorScheme.outline,
                              ),
                            ),
                          ),
                        )
                      : Column(
                          children: _categories.map((cat) {
                            final catColor = ColorUtils.fromInt(
                              cat.categoryColor,
                            );
                            final catIcon = IconUtils.fromString(
                              cat.categoryIcon,
                            );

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
                                child: InkWell(
                                  onTap: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => HistoryScreen(
                                          filterCategory: cat.categoryName,
                                        ),
                                      ),
                                    );
                                    _loadData();
                                  },
                                  borderRadius: AppShapes.mediumRadius,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(
                                                AppDimensions.spacingSm,
                                              ),
                                              decoration: BoxDecoration(
                                                color: catColor.withValues(
                                                  alpha: 0.2,
                                                ),
                                                borderRadius:
                                                    AppShapes.smallRadius,
                                              ),
                                              child: Icon(
                                                catIcon,
                                                color: catColor,
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(
                                              width: AppDimensions.spacingMd,
                                            ),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    cat.categoryName,
                                                    style: textTheme.titleMedium
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: colorScheme
                                                              .onSurface,
                                                        ),
                                                  ),
                                                  Text(
                                                    '${cat.percentageOfTotal.toStringAsFixed(1)}% of total • ${cat.transactionCount} txs',
                                                    style: textTheme.bodySmall
                                                        ?.copyWith(
                                                          color: colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              '₹${cat.totalAmount.toStringAsFixed(2)}',
                                              style: textTheme.titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        colorScheme.onSurface,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Avg: ₹${cat.averageTransactionAmount.toStringAsFixed(2)}',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                            Text(
                                              'Min: ₹${cat.minTransactionAmount.toStringAsFixed(0)} • Max: ₹${cat.maxTransactionAmount.toStringAsFixed(0)}',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ],
              ),
            ),
    );
  }
}
