class WeeklyDateUtils {
  /// Returns the start of the week (Monday at 00:00:00.000) for the given [date].
  static DateTime getWeekStart(DateTime date) {
    final dateOnly = DateTime(date.year, date.month, date.day);
    return DateTime(
      dateOnly.year,
      dateOnly.month,
      dateOnly.day - (dateOnly.weekday - 1),
    );
  }

  /// Calculates the date range for the latest completed week relative to [referenceDate].
  ///
  /// The latest completed week is the most recent Monday-to-Sunday period that has fully ended.
  /// Returns a record with start (Monday 00:00:00.000) and exclusive end (following Monday 00:00:00.000).
  static ({DateTime start, DateTime end}) getLatestCompletedWeekRange([
    DateTime? referenceDate,
  ]) {
    final now = referenceDate ?? DateTime.now();
    final currentWeekStart = getWeekStart(now);
    final start = DateTime(
      currentWeekStart.year,
      currentWeekStart.month,
      currentWeekStart.day - 7,
    );
    return (start: start, end: currentWeekStart);
  }

  /// Calculates the date range for the previous completed week relative to [referenceDate].
  ///
  /// Returns a record with start (Monday 00:00:00.000) and exclusive end (following Monday 00:00:00.000).
  static ({DateTime start, DateTime end}) getPreviousCompletedWeekRange([
    DateTime? referenceDate,
  ]) {
    final latest = getLatestCompletedWeekRange(referenceDate);
    final start = DateTime(
      latest.start.year,
      latest.start.month,
      latest.start.day - 7,
    );
    return (start: start, end: latest.start);
  }

  /// Returns 12 consecutive completed Monday-to-Sunday week ranges in chronological order
  /// (oldest week first, latest completed week last), relative to [referenceDate].
  static List<({DateTime start, DateTime end})> getTwelveCompletedWeeksRanges([
    DateTime? referenceDate,
  ]) {
    final latest = getLatestCompletedWeekRange(referenceDate);
    final list = <({DateTime start, DateTime end})>[];
    for (var i = 11; i >= 0; i--) {
      final weekStart = DateTime(
        latest.start.year,
        latest.start.month,
        latest.start.day - (i * 7),
      );
      final weekEnd = DateTime(
        weekStart.year,
        weekStart.month,
        weekStart.day + 7,
      );
      list.add((start: weekStart, end: weekEnd));
    }
    return list;
  }
}
