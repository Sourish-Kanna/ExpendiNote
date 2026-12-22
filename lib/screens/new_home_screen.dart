import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../models/transaction.dart' as txmodel show Transaction;
import '../repositories/settings_repository.dart';
import '../repositories/transaction_repository.dart' show TransactionRepository;
import '../services/notification_service.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_shapes.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/summary_card.dart';
import '../widgets/transaction_card.dart';
import '../widgets/transaction_options_bottom_sheet.dart';
import 'add_spending_screen.dart' show AddSpendingScreen;
import 'analysis/history_screen.dart';
import 'analysis/unified_summary_screen.dart';
import 'category/category_management_screen.dart';
import 'search_screen.dart' show SearchScreen;
import 'settings_screen.dart' show SettingsScreen;
import 'spending_detail_screen.dart' show SpendingDetailScreen;

class NewHomeScreen extends StatefulWidget {
  const NewHomeScreen({super.key});

  @visibleForTesting
  static void resetLaunchSessionForTesting() {
    _NewHomeScreenState._launchHandledThisSession = false;
  }

  @override
  State<NewHomeScreen> createState() => _NewHomeScreenState();
}

class _NewHomeScreenState extends State<NewHomeScreen> {
  static bool _launchHandledThisSession = false;

  List<txmodel.Transaction> _recentSpendings = [];
  double _todayTotal = 0;
  double _monthlyTotal = 0;
  bool _isLoading = true;
  bool _showWelcomeBanner = false;
  final ValueNotifier<int> _refreshNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _refreshSpendings();
    _refreshNotifier.addListener(_refreshSpendings);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowLaunchHint();
    });
  }

  Future<void> _checkAndShowLaunchHint() async {
    if (_launchHandledThisSession) return;
    _launchHandledThisSession = true;

    final currentCount =
        await SettingsRepository.getInt(SettingsRepository.launchCountKey) ?? 0;
    final newCount = currentCount + 1;
    await SettingsRepository.set(
      SettingsRepository.launchCountKey,
      newCount.toString(),
    );

    if (newCount == 1 && mounted) {
      setState(() => _showWelcomeBanner = true);
      AppSnackBar.show(
        context,
        message: 'Long-press a transaction for more options.',
      );
    } else if (newCount <= 5 && mounted) {
      AppSnackBar.show(
        context,
        message: 'Long-press a transaction for more options.',
      );
    }
  }

  @override
  void dispose() {
    _refreshNotifier.removeListener(_refreshSpendings);
    _refreshNotifier.dispose();
    super.dispose();
  }

  Future<void> _refreshSpendings() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final data = await TransactionRepository.getAllTransactions();

    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final monthStr = DateFormat('yyyy-MM').format(now);

    final todayTotal = data
        .where(
          (s) =>
              s.includeInSpendingAnalysis &&
              DateFormat('yyyy-MM-dd').format(s.date) == todayStr,
        )
        .fold(0.0, (sum, item) => sum + item.amount);

    final monthlyTotal = data
        .where(
          (s) =>
              s.includeInSpendingAnalysis &&
              DateFormat('yyyy-MM').format(s.date) == monthStr,
        )
        .fold(0.0, (sum, item) => sum + item.amount);

    if (!mounted) return;
    setState(() {
      _recentSpendings = data.take(15).toList();
      _todayTotal = todayTotal;
      _monthlyTotal = monthlyTotal;
      _isLoading = false;
    });
  }

  void _navigateToAnalysis() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            UnifiedSummaryScreen(refreshNotifier: _refreshNotifier),
      ),
    );
  }

  void _navigateToDailySummary() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HistoryScreen()),
    ).then((_) {
      _refreshNotifier.value++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Expendi Note',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        backgroundColor: colorScheme.surface,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.category),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CategoryManagementScreen(),
                ),
              ).then((_) {
                _refreshNotifier.value++;
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              ).then((_) {
                _refreshNotifier.value++;
              });
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: .center,
                crossAxisAlignment: .center,
                children: [
                  CircularProgressIndicator(),
                  Text("Your Spending"),
                  Text("are Loading..."),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _refreshSpendings,
              child: CustomScrollView(
                slivers: [
                  if (_showWelcomeBanner)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Card(
                          elevation: 0,
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppShapes.mediumRadius,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(
                              AppDimensions.paddingPage,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.waving_hand_rounded,
                                      color: colorScheme.primary,
                                    ),
                                    const SizedBox(
                                      width: AppDimensions.spacingSm,
                                    ),
                                    Expanded(
                                      child: Text(
                                        'Welcome to ExpendiNote!',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.close, size: 20),
                                      onPressed: () => setState(
                                        () => _showWelcomeBanner = false,
                                      ),
                                      tooltip: 'Dismiss',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Your private, local-first expense tracker. Here is a quick tour:\n\n'
                                  '• Tap + below to record spending.\n'
                                  '• Tap the Analytics card for charts & insights.\n'
                                  '• Use the search bar above to find expenses.\n'
                                  '• Tap the top-right icons for Categories & Settings (CSV/PDF Export & Backup).',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Search Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: SearchBar(
                        hintText: 'Search Expense',
                        readOnly: true,
                        trailing: const [Icon(Icons.search)],
                        elevation: WidgetStateProperty.all(0),
                        backgroundColor: WidgetStateProperty.all(
                          colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.5,
                          ),
                        ),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const SearchScreen(),
                            ),
                          );
                          _refreshNotifier.value++;
                        },
                      ),
                    ),
                  ),

                  // Analysis Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: InkWell(
                        onTap: _navigateToAnalysis,
                        child: Row(
                          children: [
                            Text(
                              'Analysis',
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Analysis Summary Card
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SummaryCard(
                        onTap: _navigateToAnalysis,
                        items: [
                          MetricItem(
                            label: 'Today',
                            value: '₹${_todayTotal.toStringAsFixed(2)}',
                          ),
                          MetricItem(
                            label: 'This Month',
                            value: '₹${_monthlyTotal.toStringAsFixed(2)}',
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Recent Activity Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16,
                      ),
                      child: InkWell(
                        onTap: _navigateToDailySummary,
                        child: Row(
                          children: [
                            Text(
                              'Recent Activity',
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Activity List
                  _recentSpendings.isEmpty
                      ? SliverFillRemaining(
                          hasScrollBody: false,
                          child: _buildEmptyState(colorScheme),
                        )
                      : SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              final spending = _recentSpendings[index];
                              return TransactionCard(
                                transaction: spending,
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          SpendingDetailScreen(
                                            transaction: spending,
                                          ),
                                    ),
                                  );
                                  _refreshNotifier.value++;
                                },
                                onLongPress: () async {
                                  final navigator = Navigator.of(context);
                                  final action =
                                      await showTransactionOptionsBottomSheet(
                                        context: context,
                                        transaction: spending,
                                      );
                                  if (!mounted || action == null) return;
                                  if (action == TransactionOption.edit) {
                                    await navigator.push(
                                      MaterialPageRoute(
                                        builder: (_) => AddSpendingScreen(
                                          transaction: spending,
                                        ),
                                      ),
                                    );
                                    _refreshNotifier.value++;
                                  } else if (action ==
                                      TransactionOption.delete) {
                                    _confirmDelete(spending);
                                  }
                                },
                              );
                            }, childCount: _recentSpendings.length),
                          ),
                        ),

                  const SliverToBoxAdapter(child: SizedBox(height: 80)),
                ],
              ),
            ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (kDebugMode) ...[
            FloatingActionButton.small(
              heroTag: 'test_notification_fab',
              tooltip: 'Test Notification',
              onPressed: () async {
                await NotificationService.instance.showWeeklyNotification();
                if (context.mounted) {
                  AppSnackBar.show(context, message: 'Test notification sent!');
                }
              },
              child: const Icon(Icons.notification_add),
            ),
            const SizedBox(height: 12),
          ],
          FloatingActionButton.large(
            heroTag: 'add_spending_fab',
            tooltip: 'Add Spending',
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddSpendingScreen(),
                ),
              );
              if (result == true) {
                _refreshNotifier.value++;
              }
            },
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long, size: 64, color: colorScheme.outline),
          const SizedBox(height: 16),
          const Text('No spending noted yet.'),
        ],
      ),
    );
  }

  void _confirmDelete(txmodel.Transaction spending) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Spending?'),
        content: const Text('Are you sure you want to delete this entry?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await TransactionRepository.deleteTransaction(spending.id!);
              _refreshNotifier.value++;
            },
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}
