class WeeklyDateUtils {
  /// Returns the start of the week (Sunday at 00:00:00.000) for the given [date].
  static DateTime getWeekStart(DateTime date) {
    final dateOnly = DateTime(date.year, date.month, date.day);
    return DateTime(dateOnly.year, dateOnly.month, dateOnly.day - (dateOnly.weekday % 7));
  }

  /// Calculates the date range for the latest completed week relative to [referenceDate].
  ///
  /// The latest completed week is the most recent Sunday-to-Saturday period that has fully ended.
  /// Returns a record with start (Sunday 00:00:00.000) and exclusive end (following Sunday 00:00:00.000).
  static ({DateTime start, DateTime end}) getLatestCompletedWeekRange([DateTime? referenceDate]) {
    final now = referenceDate ?? DateTime.now();
    final currentWeekStart = getWeekStart(now);
    final start = DateTime(currentWeekStart.year, currentWeekStart.month, currentWeekStart.day - 7);
    return (start: start, end: currentWeekStart);
  }

  /// Calculates the date range for the previous completed week relative to [referenceDate].
  ///
  /// Returns a record with start (Sunday 00:00:00.000) and exclusive end (following Sunday 00:00:00.000).
  static ({DateTime start, DateTime end}) getPreviousCompletedWeekRange([DateTime? referenceDate]) {
    final latest = getLatestCompletedWeekRange(referenceDate);
    final start = DateTime(latest.start.year, latest.start.month, latest.start.day - 7);
    return (start: start, end: latest.start);
  }

  /// Returns 12 consecutive completed Sunday-to-Saturday week ranges in chronological order
  /// (oldest week first, latest completed week last), relative to [referenceDate].
  static List<({DateTime start, DateTime end})> getTwelveCompletedWeeksRanges([DateTime? referenceDate]) {
    final latest = getLatestCompletedWeekRange(referenceDate);
    final list = <({DateTime start, DateTime end})>[];
    for (var i = 11; i >= 0; i--) {
      final weekStart = DateTime(latest.start.year, latest.start.month, latest.start.day - (i * 7));
      final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
      list.add((start: weekStart, end: weekEnd));
    }
    return list;
  }

  /// Returns all completed Sunday-to-Saturday week ranges within the given [start] and [end] bounds.
  static List<({DateTime start, DateTime end})> getWeeksInRange(DateTime start, DateTime end) {
    final list = <({DateTime start, DateTime end})>[];
    var currentStart = getWeekStart(start);
    while (currentStart.isBefore(end)) {
      final nextStart = DateTime(currentStart.year, currentStart.month, currentStart.day + 7);
      if (!currentStart.isAfter(end) && nextStart.isAfter(start)) {
        list.add((start: currentStart, end: nextStart));
      }
      currentStart = nextStart;
    }
    if (list.isEmpty) {
      final latest = getLatestCompletedWeekRange(end);
      list.add(latest);
    }
    return list;
  }

  /// Returns a [DateTime] exactly 3 calendar months before [date].
  ///
  /// Clamps the day to the maximum days of the target month if necessary
  /// (e.g. May 31 -> Feb 28 in non-leap years, Feb 29 in leap years).
  static DateTime getThreeMonthsAgo(DateTime date) {
    var year = date.year;
    var month = date.month - 3;
    if (month <= 0) {
      month += 12;
      year -= 1;
    }
    final maxDaysInMonth = DateTime(year, month + 1, 0).day;
    final day = date.day > maxDaysInMonth ? maxDaysInMonth : date.day;
    return DateTime(year, month, day, date.hour, date.minute, date.second, date.millisecond, date.microsecond);
  }

  /// Determines whether the user is inactive by checking if [lastActivity] is strictly older
  /// than three calendar months relative to [referenceDate].
  ///
  /// Returns `false` if [lastActivity] is `null` (safe default for new or existing un-timestamped installs).
  static bool isUserInactive({required DateTime? lastActivity, DateTime? referenceDate}) {
    if (lastActivity == null) return false;
    final ref = referenceDate ?? DateTime.now();
    final threshold = getThreeMonthsAgo(ref);
    return lastActivity.isBefore(threshold);
  }
}
