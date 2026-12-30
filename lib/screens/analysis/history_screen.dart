import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../models/transaction.dart' as txmodel;
import '../../repositories/transaction_repository.dart';
import '../../services/analytics_service.dart';
import '../../theme/app_dimensions.dart';
import '../../widgets/analytics/analytics_filter_controls.dart';
import '../../widgets/summary_card.dart';
import '../../widgets/transaction_options_bottom_sheet.dart';
import '../../widgets/transaction_card.dart';
import '../add_spending_screen.dart';
import '../spending_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  final String? filterDate; // yyyy-MM-dd
  final String? filterCategory;
  final String? filterMonth; // MMM yyyy
  final AnalyticsDateRange? dateRange;
  final AnalyticsTransactionFilter? transactionFilter;

  const HistoryScreen({
    super.key,
    this.filterDate,
    this.filterCategory,
    this.filterMonth,
    this.dateRange,
    this.transactionFilter,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Map<String, List<txmodel.Transaction>> _groupedSpendings = {};
  bool _isLoading = true;
  bool _hasChanged = false;
  late AnalyticsDateRange _selectedRange;
  late AnalyticsTransactionFilter _selectedFilter;

  @override
  void initState() {
    super.initState();
    _selectedRange = widget.dateRange ?? AnalyticsDateRange.thisYear();
    _selectedFilter = widget.transactionFilter ?? AnalyticsTransactionFilter.includedOnly;
    _loadHistory();
  }

  Future<void> _loadHistory({bool showLoadingIndicator = true}) async {
    if (showLoadingIndicator && mounted) {
      setState(() => _isLoading = true);
    }
    final allSpendings = await AnalyticsService.loadTransactions(range: _selectedRange, filter: _selectedFilter);

    final Map<String, List<txmodel.Transaction>> grouped = {};
    for (final s in allSpendings) {
      final dateStr = DateFormat('yyyy-MM-dd').format(s.date);
      final monthStr = DateFormat('MMM yyyy').format(s.date);

      // Filtering logic
      if (widget.filterDate != null && dateStr != widget.filterDate) continue;
      if (widget.filterCategory != null && s.categoryName != widget.filterCategory) {
        continue;
      }
      if (widget.filterMonth != null && monthStr != widget.filterMonth) {
        continue;
      }

      if (!grouped.containsKey(dateStr)) {
        grouped[dateStr] = [];
      }
      grouped[dateStr]!.add(s);
    }

    // Show the newest transactions first within each day.
    for (final dailySpendings in grouped.values) {
      dailySpendings.sort((a, b) => b.date.compareTo(a.date));
    }

    if (!mounted) return;
    setState(() {
      _groupedSpendings = grouped;
      _isLoading = false;
    });
  }

  void _deleteSpending(int id) async {
    await TransactionRepository.deleteTransaction(id);
    _hasChanged = true;
    _loadHistory();
  }

  void _confirmDelete(txmodel.Transaction spending) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Spending?'),
        content: const Text('Are you sure you want to delete this entry?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              _deleteSpending(spending.id!);
              Navigator.pop(context);
            },
            child: Text('Delete', style: textTheme.labelLarge?.copyWith(color: colorScheme.error)),
          ),
        ],
      ),
    );
  }

  double _calculateDailyTotal(List<txmodel.Transaction> spendings) {
    return spendings.fold(0.0, (sum, item) => sum + item.amount);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final sortedDates = _groupedSpendings.keys.toList()..sort((a, b) => b.compareTo(a));

    final totalFilteredAmount = sortedDates
        .expand((d) => _groupedSpendings[d]!)
        .fold(0.0, (sum, item) => sum + item.amount);
    final totalEntriesCount = sortedDates.expand((d) => _groupedSpendings[d]!).length;

    String title = 'History';
    if (widget.filterDate != null) {
      title = DateFormat('EEEE, MMM dd').format(DateTime.parse(widget.filterDate!));
    } else if (widget.filterCategory != null) {
      title = widget.filterCategory!;
    } else if (widget.filterMonth != null) {
      title = widget.filterMonth!;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, _hasChanged);
      },
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        appBar: AppBar(
          title: Text(title),
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context, _hasChanged)),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: () => _loadHistory(showLoadingIndicator: false),
                child: sortedDates.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                        children: [
                          AnalyticsFilterBar(
                            selectedRange: _selectedRange,
                            onRangeChanged: (range) {
                              setState(() => _selectedRange = range);
                              _loadHistory();
                            },
                            selectedFilter: _selectedFilter,
                            onFilterChanged: (filter) {
                              setState(() => _selectedFilter = filter);
                              _loadHistory();
                            },
                          ),
                          const SizedBox(height: AppDimensions.spacingMd),
                          SizedBox(
                            height: 400,
                            child: Center(
                              child: Text(
                                'No transactions found for this selection.',
                                style: textTheme.bodyLarge?.copyWith(color: colorScheme.onSurfaceVariant),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        children: [
                          AnalyticsFilterBar(
                            selectedRange: _selectedRange,
                            onRangeChanged: (range) {
                              setState(() => _selectedRange = range);
                              _loadHistory();
                            },
                            selectedFilter: _selectedFilter,
                            onFilterChanged: (filter) {
                              setState(() => _selectedFilter = filter);
                              _loadHistory();
                            },
                          ),
                          const SizedBox(height: AppDimensions.spacingMd),
                          SummaryCard(
                            items: [
                              MetricItem(label: 'Total Amount', value: '₹${totalFilteredAmount.toStringAsFixed(2)}'),
                              MetricItem(label: 'Total Entries', value: '$totalEntriesCount'),
                            ],
                          ),
                          const SizedBox(height: AppDimensions.spacingMd),
                          for (final dateStr in sortedDates) ...[
                            _buildDateGroup(context, dateStr, _groupedSpendings[dateStr]!, colorScheme, textTheme),
                            const SizedBox(height: AppDimensions.spacingMd),
                          ],
                        ],
                      ),
              ),
      ),
    );
  }

  Widget _buildDateGroup(
    BuildContext context,
    String dateStr,
    List<txmodel.Transaction> spendings,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final parsedDate = DateTime.parse(dateStr);
    final dateDisplay = DateFormat('EEE, MMM d, yyyy').format(parsedDate);
    final dailyTotal = _calculateDailyTotal(spendings);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              dateDisplay,
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
            ),
            Text(
              '₹${dailyTotal.toStringAsFixed(2)}',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.spacingSm),
        for (final spending in spendings) ...[
          TransactionCard(
            transaction: spending,
            onTap: () async {
              final updated = await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => SpendingDetailScreen(transaction: spending)),
              );
              if (updated == true) {
                _hasChanged = true;
                _loadHistory();
              }
            },
            onLongPress: () async {
              final navigator = Navigator.of(context);
              final action = await showTransactionOptionsBottomSheet(
                context: context,
                transaction: spending,
              );
              if (!mounted || action == null) return;

              if (action == TransactionOption.edit) {
                final updated = await navigator.push(
                  MaterialPageRoute(builder: (_) => AddSpendingScreen(transaction: spending)),
                );
                if (updated == true) {
                  _hasChanged = true;
                  _loadHistory();
                }
              } else if (action == TransactionOption.delete) {
                _confirmDelete(spending);
              }
            },
          ),
          const SizedBox(height: AppDimensions.spacingXs),
        ],
      ],
    );
  }
}
