import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../models/transaction.dart' as txmodel;
import '../../repositories/transaction_repository.dart';
import '../../services/analytics_service.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../widgets/summary_card.dart';
import 'history_screen.dart';

class MonthlySummaryScreen extends StatefulWidget {
  const MonthlySummaryScreen({super.key});

  @override
  State<MonthlySummaryScreen> createState() => _MonthlySummaryScreenState();
}

class _MonthlySummaryScreenState extends State<MonthlySummaryScreen> {
  Map<String, List<txmodel.Transaction>> _monthlySpendings = {};
  List<String> _sortedMonths = [];
  bool _isLoading = true;
  AnalyticsTransactionFilter _selectedFilter = AnalyticsTransactionFilter.includedOnly;

  @override
  void initState() {
    super.initState();
    _loadMonthlySummary();
  }

  Future<void> _loadMonthlySummary() async {
    setState(() => _isLoading = true);
    final allSpendings = AnalyticsService.filterTransactions(
      await TransactionRepository.getAllTransactions(),
      filter: _selectedFilter,
    );

    final Map<String, List<txmodel.Transaction>> grouped = {};
    for (final s in allSpendings) {
      final monthStr = DateFormat('yyyy-MM').format(s.date);
      if (!grouped.containsKey(monthStr)) {
        grouped[monthStr] = [];
      }
      grouped[monthStr]!.add(s);
    }

    final sorted = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    if (!mounted) return;
    setState(() {
      _monthlySpendings = grouped;
      _sortedMonths = sorted;
      _isLoading = false;
    });
  }

  double _calculateMonthlyTotal(List<txmodel.Transaction> spendings) {
    return spendings.fold(0.0, (sum, item) => sum + item.amount);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final grandTotal = _monthlySpendings.values
        .expand((list) => list)
        .fold(0.0, (sum, item) => sum + item.amount);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text('Monthly Summary', style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        backgroundColor: colorScheme.surface,
        scrolledUnderElevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppDimensions.paddingPage),
              itemCount: _sortedMonths.isEmpty ? 3 : _sortedMonths.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppDimensions.spacingMd),
                    child: SummaryCard(
                      items: [
                        MetricItem(label: 'Total Amount', value: '₹${grandTotal.toStringAsFixed(0)}'),
                        MetricItem(label: 'Months Count', value: '${_sortedMonths.length}'),
                      ],
                    ),
                  );
                }
                if (index == 1) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppDimensions.spacingMd),
                    child: DropdownButtonFormField<AnalyticsTransactionFilter>(
                      value: _selectedFilter,
                      decoration: const InputDecoration(labelText: 'Transaction filter'),
                      items: const [
                        DropdownMenuItem(value: AnalyticsTransactionFilter.includedOnly, child: Text('Included')),
                        DropdownMenuItem(value: AnalyticsTransactionFilter.excludedOnly, child: Text('Excluded')),
                        DropdownMenuItem(value: AnalyticsTransactionFilter.all, child: Text('All')),
                      ],
                      onChanged: (filter) {
                        if (filter == null || filter == _selectedFilter) return;
                        setState(() => _selectedFilter = filter);
                        _loadMonthlySummary();
                      },
                    ),
                  );
                }

                if (_sortedMonths.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppDimensions.spacingXl),
                    child: Column(
                      children: [
                        Icon(Icons.calendar_month, size: 64, color: colorScheme.outline),
                        const SizedBox(height: AppDimensions.spacingMd),
                        Text(
                          'No monthly spending history found for this filter.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyLarge?.copyWith(color: colorScheme.outline),
                        ),
                      ],
                    ),
                  );
                }

                final monthStr = _sortedMonths[index - 2];
                final spendings = _monthlySpendings[monthStr]!;
                final monthlyTotal = _calculateMonthlyTotal(spendings);
                final date = DateTime.parse('$monthStr-01');
                final filterMonthStr = DateFormat('MMM yyyy').format(date);

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.spacingSm),
                  child: Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(borderRadius: AppShapes.mediumRadius),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.paddingPage,
                        vertical: AppDimensions.spacingXs,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(AppDimensions.spacingSm),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.15),
                          borderRadius: AppShapes.smallRadius,
                        ),
                        child: Icon(Icons.calendar_month, color: colorScheme.primary, size: 20),
                      ),
                      title: Text(
                        DateFormat('MMMM yyyy').format(date),
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        '${spendings.length} entries',
                        style: textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '₹${monthlyTotal.toStringAsFixed(0)}',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.chevron_right, size: 20),
                        ],
                      ),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => HistoryScreen(
                              filterMonth: filterMonthStr,
                              transactionFilter: _selectedFilter,
                            ),
                          ),
                        );
                        _loadMonthlySummary();
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
