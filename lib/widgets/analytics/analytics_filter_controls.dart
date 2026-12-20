import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';

/// Reusable date-range preset and custom-range selector for analytics screens.
class AnalyticsDateRangeSelector extends StatelessWidget {
  final AnalyticsDateRange selectedRange;
  final ValueChanged<AnalyticsDateRange> onRangeChanged;

  const AnalyticsDateRangeSelector({
    super.key,
    required this.selectedRange,
    required this.onRangeChanged,
  });

  String _customLabel() {
    if (selectedRange.preset != AnalyticsDateRangePreset.custom) {
      return 'Custom';
    }
    final inclusiveEnd = DateTime(
      selectedRange.end.year,
      selectedRange.end.month,
      selectedRange.end.day - 1,
    );
    final fmt = DateFormat('MMM d');
    return '${fmt.format(selectedRange.start)} – ${fmt.format(inclusiveEnd)}';
  }

  Future<void> _pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialEnd = DateTime(
      selectedRange.end.year,
      selectedRange.end.month,
      selectedRange.end.day - 1,
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: selectedRange.start,
        end: initialEnd.isAfter(today) ? today : initialEnd,
      ),
    );
    if (picked == null) return;
    onRangeChanged(
      AnalyticsDateRange.custom(
        startInclusive: picked.start,
        endInclusive: picked.end,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final presets =
        <(AnalyticsDateRangePreset, String, AnalyticsDateRange Function())>[
          (
            AnalyticsDateRangePreset.thisMonth,
            'This Month',
            () => AnalyticsDateRange.currentMonth(),
          ),
          (
            AnalyticsDateRangePreset.lastMonth,
            'Last Month',
            () => AnalyticsDateRange.lastMonth(),
          ),
          (
            AnalyticsDateRangePreset.last3Months,
            '3 Months',
            () => AnalyticsDateRange.lastNMonths(3),
          ),
          (
            AnalyticsDateRangePreset.last6Months,
            '6 Months',
            () => AnalyticsDateRange.lastNMonths(6),
          ),
          (
            AnalyticsDateRangePreset.thisYear,
            'This Year',
            () => AnalyticsDateRange.thisYear(),
          ),
        ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (preset, label, builder) in presets) ...[
            ChoiceChip(
              label: Text(label),
              selected: selectedRange.preset == preset,
              onSelected: (_) => onRangeChanged(builder()),
              shape: RoundedRectangleBorder(
                borderRadius: AppShapes.smallRadius,
              ),
            ),
            const SizedBox(width: AppDimensions.spacingSm),
          ],
          ChoiceChip(
            avatar: const Icon(Icons.date_range, size: 16),
            label: Text(_customLabel()),
            selected: selectedRange.preset == AnalyticsDateRangePreset.custom,
            onSelected: (_) => _pickCustomRange(context),
            shape: RoundedRectangleBorder(borderRadius: AppShapes.smallRadius),
          ),
        ],
      ),
    );
  }
}

/// Reusable three-mode transaction eligibility filter control.
class AnalyticsTransactionFilterSelector extends StatelessWidget {
  final AnalyticsTransactionFilter selectedFilter;
  final ValueChanged<AnalyticsTransactionFilter> onFilterChanged;

  const AnalyticsTransactionFilterSelector({
    super.key,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<AnalyticsTransactionFilter>(
        segments: const [
          ButtonSegment<AnalyticsTransactionFilter>(
            value: AnalyticsTransactionFilter.includedOnly,
            label: Text('Included'),
          ),
          ButtonSegment<AnalyticsTransactionFilter>(
            value: AnalyticsTransactionFilter.excludedOnly,
            label: Text('Excluded'),
          ),
          ButtonSegment<AnalyticsTransactionFilter>(
            value: AnalyticsTransactionFilter.all,
            label: Text('All'),
          ),
        ],
        selected: {selectedFilter},
        onSelectionChanged: (selection) {
          if (selection.isNotEmpty) {
            onFilterChanged(selection.first);
          }
        },
        showSelectedIcon: false,
      ),
    );
  }
}
