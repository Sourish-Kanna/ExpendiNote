import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/transaction.dart' as txmodel;
import '../../repositories/transaction_repository.dart';
import '../../services/export_service.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';
import '../../utils/color_utils.dart';
import '../../utils/icon_utils.dart';
import '../../widgets/app_snackbar.dart';
import 'category_summary_screen.dart';
import 'daily_summary_screen.dart';
import 'history_screen.dart';
import 'monthly_summary_screen.dart';
import 'weekly_report_screen.dart';

class UnifiedSummaryScreen extends StatefulWidget {
  final ValueNotifier<int> refreshNotifier;
  const UnifiedSummaryScreen({super.key, required this.refreshNotifier});

  @override
  State<UnifiedSummaryScreen> createState() => _UnifiedSummaryScreenState();
}

class _UnifiedSummaryScreenState extends State<UnifiedSummaryScreen> {
  List<txmodel.Transaction> _allSpendings = [];
  bool _isLoading = true;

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
    setState(() => _isLoading = true);
    final data = await TransactionRepository.getAllTransactions();
    if (!mounted) return;
    setState(() {
      _allSpendings = data;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final totalAnalysisSpending = _allSpendings
        .where((s) => s.includeInSpendingAnalysis)
        .fold(0.0, (sum, item) => sum + item.amount);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Analysis',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        backgroundColor: colorScheme.surface,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share CSV',

            onPressed: () async {
              if (_allSpendings.isEmpty) {
                AppSnackBar.show(context, message: 'No data to export');
                return;
              }

              try {
                final result = await ExportService().exportToCSV(_allSpendings);

                if (!context.mounted) return;

                AppSnackBar.show(
                  context,
                  message:
                      'CSV exported successfully\nSaved to ${result.displayPath}',
                  duration: const Duration(seconds: 6),
                  action: SnackBarAction(
                    label: 'Share',
                    onPressed: () {
                      SharePlus.instance.share(
                        ShareParams(
                          files: [
                            XFile.fromData(
                              utf8.encode(result.content),
                              name: result.fileName,
                              mimeType: 'text/csv',
                            ),
                          ],
                          subject: 'Transactions Export',
                        ),
                      );
                    },
                  ),
                );
              } catch (e) {
                if (!context.mounted) return;

                AppSnackBar.show(context, message: 'CSV export failed: $e');
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                children: [
                  // Overview Primary Metric Card
                  Card(
                    elevation: 0,
                    color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppShapes.extraLargeRadius,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 24,
                        horizontal: 16,
                      ),
                      child: IntrinsicHeight(
                        child: Row(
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
                                    '₹${totalAnalysisSpending.toStringAsFixed(2)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                                    '${_allSpendings.length}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                  const SizedBox(height: 16),

                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerLow,
                    shape: AppShapes.mediumShape,
                    child: ListTile(
                      leading: Icon(
                        Icons.bar_chart_rounded,
                        color: colorScheme.primary,
                      ),
                      title: const Text('Weekly Report'),
                      subtitle: const Text(
                        'Completed weeks, category trends & 12-week history',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const WeeklyReportScreen(),
                          ),
                        );
                        _loadData();
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  _buildSectionHeader(context, 'Categories', () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const CategorySummaryScreen(),
                      ),
                    );
                    _loadData();
                  }),
                  _buildCategoryOverview(colorScheme, textTheme),
                  const SizedBox(height: 24),

                  _buildSectionHeader(context, 'Monthly Trends', () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const MonthlySummaryScreen(),
                      ),
                    );
                    _loadData();
                  }),
                  _buildMonthlyOverview(colorScheme, textTheme),
                  const SizedBox(height: 24),

                  _buildSectionHeader(context, 'Daily Activity', () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DailySummaryScreen(),
                      ),
                    );
                    _loadData();
                  }),
                  _buildDailyOverview(colorScheme, textTheme),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title,
    VoidCallback onSeeAll,
  ) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          TextButton(
            onPressed: onSeeAll,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'See all',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryOverview(ColorScheme colorScheme, TextTheme textTheme) {
    Map<int, _CategorySummary> categoryStats = {};
    for (var s in _allSpendings) {
      final id = s.categoryId ?? -1;
      if (!categoryStats.containsKey(id)) {
        categoryStats[id] = _CategorySummary(
          name: s.categoryName ?? 'Other',
          icon: s.categoryIcon,
          color: s.categoryColor,
          total: 0,
        );
      }
      categoryStats[id]!.total += s.amount;
    }
    final sorted = categoryStats.entries.toList()
      ..sort((a, b) => b.value.total.compareTo(a.value.total));
    final top3 = sorted.take(3).toList();

    if (top3.isEmpty) {
      return _buildEmptySection(
        textTheme,
        colorScheme,
        'No categories recorded.',
      );
    }

    final totalCategorySpending = categoryStats.values.fold(
      0.0,
      (sum, c) => sum + c.total,
    );

    return Column(
      children: top3.map((entry) {
        final stat = entry.value;
        final percentage = totalCategorySpending > 0
            ? (stat.total / totalCategorySpending) * 100
            : 0.0;
        final catColor = ColorUtils.fromInt(stat.color);
        final catIcon = IconUtils.fromString(stat.icon);

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            elevation: 0,
            color: catColor.withValues(alpha: 0.12),
            shape: RoundedRectangleBorder(borderRadius: AppShapes.mediumRadius),
            child: InkWell(
              onTap: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        HistoryScreen(filterCategory: stat.name),
                  ),
                );
                if (result == true) {
                  _loadData();
                  widget.refreshNotifier.value++;
                }
              },
              borderRadius: AppShapes.mediumRadius,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(AppDimensions.spacingSm),
                          decoration: BoxDecoration(
                            color: catColor.withValues(alpha: 0.2),
                            borderRadius: AppShapes.smallRadius,
                          ),
                          child: Icon(catIcon, color: catColor, size: 20),
                        ),
                        SizedBox(width: AppDimensions.spacingMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                stat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                '${percentage.toStringAsFixed(1)}% of total',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: Text(
                            '₹${stat.total.toStringAsFixed(0)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_right, size: 20),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: percentage / 100,
                      backgroundColor: catColor.withValues(alpha: 0.2),
                      color: catColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMonthlyOverview(ColorScheme colorScheme, TextTheme textTheme) {
    Map<String, List<txmodel.Transaction>> monthlyGroups = {};
    for (var s in _allSpendings) {
      if (!s.includeInSpendingAnalysis) continue;
      final month = DateFormat('MMM yyyy').format(s.date);
      monthlyGroups.putIfAbsent(month, () => []).add(s);
    }
    final sortedMonths = monthlyGroups.keys.toList()
      ..sort((a, b) => _compareMonths(b, a));
    final topMonths = sortedMonths.take(3).toList();

    if (topMonths.isEmpty) {
      return _buildEmptySection(textTheme, colorScheme, 'No monthly data.');
    }

    return Column(
      children: topMonths.map((monthKey) {
        final spendings = monthlyGroups[monthKey]!;
        final total = spendings.fold(0.0, (sum, item) => sum + item.amount);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            elevation: 0,
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(borderRadius: AppShapes.mediumRadius),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              onTap: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => HistoryScreen(filterMonth: monthKey),
                  ),
                );
                if (result == true) {
                  _loadData();
                  widget.refreshNotifier.value++;
                }
              },
              leading: Container(
                padding: EdgeInsets.all(AppDimensions.spacingSm),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.15),
                  borderRadius: AppShapes.smallRadius,
                ),
                child: Icon(
                  Icons.calendar_month,
                  color: colorScheme.primary,
                  size: 20,
                ),
              ),
              title: Text(
                monthKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              subtitle: Text(
                '${spendings.length} ${spendings.length == 1 ? 'entry' : 'entries'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        '₹${total.toStringAsFixed(0)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDailyOverview(ColorScheme colorScheme, TextTheme textTheme) {
    Map<String, List<txmodel.Transaction>> dailyGroups = {};
    for (var s in _allSpendings) {
      if (!s.includeInSpendingAnalysis) continue;
      final day = DateFormat('yyyy-MM-dd').format(s.date);
      dailyGroups.putIfAbsent(day, () => []).add(s);
    }
    final sortedDates = dailyGroups.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    final top3Dates = sortedDates.take(3).toList();

    if (top3Dates.isEmpty) {
      return _buildEmptySection(textTheme, colorScheme, 'No daily activity.');
    }

    return Column(
      children: top3Dates.map((dateStr) {
        final spendings = dailyGroups[dateStr]!;
        final dailyTotal = spendings.fold(
          0.0,
          (sum, item) => sum + item.amount,
        );
        final date = DateTime.parse(dateStr);
        final isToday =
            DateFormat('yyyy-MM-dd').format(DateTime.now()) == dateStr;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            elevation: 0,
            color: isToday
                ? colorScheme.primaryContainer.withValues(alpha: 0.3)
                : colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            shape: RoundedRectangleBorder(
              borderRadius: AppShapes.mediumRadius,
              side: isToday
                  ? BorderSide(color: colorScheme.primary, width: 1.5)
                  : BorderSide.none,
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              onTap: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => HistoryScreen(filterDate: dateStr),
                  ),
                );
                if (result == true) {
                  _loadData();
                  widget.refreshNotifier.value++;
                }
              },
              leading: Container(
                padding: EdgeInsets.all(AppDimensions.spacingSm),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.15),
                  borderRadius: AppShapes.smallRadius,
                ),
                child: Icon(
                  Icons.calendar_today,
                  color: colorScheme.primary,
                  size: 20,
                ),
              ),
              title: Text(
                isToday
                    ? 'Today • ${DateFormat('MMM dd').format(date)}'
                    : DateFormat('EEEE, MMM dd').format(date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              subtitle: Text(
                '${spendings.length} ${spendings.length == 1 ? 'item' : 'items'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        '₹${dailyTotal.toStringAsFixed(0)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isToday
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEmptySection(
    TextTheme textTheme,
    ColorScheme colorScheme,
    String message,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: textTheme.bodyMedium?.copyWith(color: colorScheme.outline),
      ),
    );
  }

  int _compareMonths(String a, String b) {
    final format = DateFormat('MMM yyyy');
    return format.parse(a).compareTo(format.parse(b));
  }
}

class _CategorySummary {
  final String name;
  final String? icon;
  final int? color;
  double total;

  _CategorySummary({
    required this.name,
    this.icon,
    this.color,
    required this.total,
  });
}
