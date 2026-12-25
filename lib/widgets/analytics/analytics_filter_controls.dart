import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/analytics_models.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_shapes.dart';

/// Combined 2-button filter bar for analysis screens.
/// Contains one filter button for Time Range and one filter button for Include/Exclude/All.
class AnalyticsFilterBar extends StatelessWidget {
  final AnalyticsDateRange selectedRange;
  final ValueChanged<AnalyticsDateRange> onRangeChanged;
  final AnalyticsTransactionFilter selectedFilter;
  final ValueChanged<AnalyticsTransactionFilter> onFilterChanged;

  const AnalyticsFilterBar({
    super.key,
    required this.selectedRange,
    required this.onRangeChanged,
    required this.selectedFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AnalyticsDateRangeSelector(selectedRange: selectedRange, onRangeChanged: onRangeChanged),
        ),
        const SizedBox(width: AppDimensions.spacingSm),
        Expanded(
          child: AnalyticsTransactionFilterSelector(selectedFilter: selectedFilter, onFilterChanged: onFilterChanged),
        ),
      ],
    );
  }
}

/// Filter button widget for selecting date-range presets and custom range for analytics.
class AnalyticsDateRangeSelector extends StatelessWidget {
  final AnalyticsDateRange selectedRange;
  final ValueChanged<AnalyticsDateRange> onRangeChanged;

  const AnalyticsDateRangeSelector({super.key, required this.selectedRange, required this.onRangeChanged});

  String _getRangeLabel() {
    switch (selectedRange.preset) {
      case AnalyticsDateRangePreset.thisMonth:
        return 'This Month';
      case AnalyticsDateRangePreset.lastMonth:
        return 'Last Month';
      case AnalyticsDateRangePreset.last3Months:
        return '3 Months';
      case AnalyticsDateRangePreset.last6Months:
        return '6 Months';
      case AnalyticsDateRangePreset.thisYear:
        return 'This Year';
      case AnalyticsDateRangePreset.allTime:
        return 'All Time';
      case AnalyticsDateRangePreset.custom:
        final inclusiveEnd = DateTime(selectedRange.end.year, selectedRange.end.month, selectedRange.end.day - 1);
        final fmt = DateFormat('MMM d');
        return '${fmt.format(selectedRange.start)} – ${fmt.format(inclusiveEnd)}';
    }
  }

  Future<void> _pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final inclusiveEnd = DateTime(selectedRange.end.year, selectedRange.end.month, selectedRange.end.day - 1);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: selectedRange.start,
        end: inclusiveEnd.isAfter(today) ? today : inclusiveEnd,
      ),
    );
    if (picked == null) return;
    onRangeChanged(AnalyticsDateRange.custom(startInclusive: picked.start, endInclusive: picked.end));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final presets = <(AnalyticsDateRangePreset, String, AnalyticsDateRange Function())>[
      (AnalyticsDateRangePreset.thisMonth, 'This Month', AnalyticsDateRange.currentMonth),
      (AnalyticsDateRangePreset.lastMonth, 'Last Month', AnalyticsDateRange.lastMonth),
      (AnalyticsDateRangePreset.last3Months, '3 Months', () => AnalyticsDateRange.lastNMonths(3)),
      (AnalyticsDateRangePreset.last6Months, '6 Months', () => AnalyticsDateRange.lastNMonths(6)),
      (AnalyticsDateRangePreset.thisYear, 'This Year', AnalyticsDateRange.thisYear),
      (AnalyticsDateRangePreset.allTime, 'All Time', AnalyticsDateRange.allTime),
    ];

    return PopupMenuButton<AnalyticsDateRangePreset>(
      tooltip: 'Select Time Range',
      onSelected: (preset) {
        if (preset == AnalyticsDateRangePreset.custom) {
          _pickCustomRange(context);
        } else {
          final match = presets.firstWhere((p) => p.$1 == preset);
          onRangeChanged(match.$3());
        }
      },
      itemBuilder: (context) => [
        for (final (preset, label, _) in presets)
          PopupMenuItem<AnalyticsDateRangePreset>(
            value: preset,
            child: Row(
              children: [
                if (selectedRange.preset == preset)
                  Icon(Icons.check, size: 18, color: colorScheme.primary)
                else
                  const SizedBox(width: 18),
                const SizedBox(width: AppDimensions.spacingSm),
                Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: selectedRange.preset == preset ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<AnalyticsDateRangePreset>(
          value: AnalyticsDateRangePreset.custom,
          child: Row(
            children: [
              Icon(
                Icons.date_range,
                size: 18,
                color: selectedRange.preset == AnalyticsDateRangePreset.custom
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppDimensions.spacingSm),
              Text(
                'Custom Range...',
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: selectedRange.preset == AnalyticsDateRangePreset.custom
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: AppShapes.smallRadius,
          border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_today, size: 18, color: colorScheme.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _getRangeLabel(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, color: colorScheme.onSurface),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 20, color: colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// Filter button widget for selecting transaction eligibility mode (Included, Excluded, All).
class AnalyticsTransactionFilterSelector extends StatelessWidget {
  final AnalyticsTransactionFilter selectedFilter;
  final ValueChanged<AnalyticsTransactionFilter> onFilterChanged;

  const AnalyticsTransactionFilterSelector({super.key, required this.selectedFilter, required this.onFilterChanged});

  String _getFilterLabel() {
    switch (selectedFilter) {
      case AnalyticsTransactionFilter.includedOnly:
        return 'Included';
      case AnalyticsTransactionFilter.excludedOnly:
        return 'Excluded';
      case AnalyticsTransactionFilter.all:
        return 'All';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final filterOptions = <(AnalyticsTransactionFilter, String, IconData)>[
      (AnalyticsTransactionFilter.includedOnly, 'Included', Icons.analytics),
      (AnalyticsTransactionFilter.excludedOnly, 'Excluded', Icons.block),
      (AnalyticsTransactionFilter.all, 'All', Icons.swap_horiz),
    ];

    return PopupMenuButton<AnalyticsTransactionFilter>(
      tooltip: 'Select Filter Mode',
      onSelected: onFilterChanged,
      itemBuilder: (context) => [
        for (final (filter, label, icon) in filterOptions)
          PopupMenuItem<AnalyticsTransactionFilter>(
            value: filter,
            child: Row(
              children: [
                if (selectedFilter == filter)
                  Icon(Icons.check, size: 18, color: colorScheme.primary)
                else
                  const SizedBox(width: 18),
                const SizedBox(width: AppDimensions.spacingSm),
                Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
                const SizedBox(width: AppDimensions.spacingSm),
                Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: selectedFilter == filter ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: AppShapes.smallRadius,
          border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune, size: 18, color: colorScheme.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _getFilterLabel(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, color: colorScheme.onSurface),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 20, color: colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
