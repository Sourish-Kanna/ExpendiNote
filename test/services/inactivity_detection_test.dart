import 'package:expend_note/services/notification_service.dart';
import 'package:expend_note/utils/weekly_date_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Inactivity Detection Tests (Phase 3)', () {
    final refDate = DateTime(2025, 10, 15, 12, 0); // Wed Oct 15, 2025

    test('Scenario 1: Existing installation with null activity timestamp defaults to active (false)', () {
      final isInactive = WeeklyDateUtils.isUserInactive(
        lastActivity: null,
        referenceDate: refDate,
      );
      expect(isInactive, false);
    });

    test('Scenario 2: Recently active user (2 days ago) is active (false)', () {
      final lastActivity = DateTime(2025, 10, 13, 10, 0);
      final isInactive = WeeklyDateUtils.isUserInactive(
        lastActivity: lastActivity,
        referenceDate: refDate,
      );
      expect(isInactive, false);
    });

    test('Scenario 3: User inactive for less than 3 calendar months (2 months ago) is active (false)', () {
      final lastActivity = DateTime(2025, 8, 20, 10, 0); // ~2 months ago
      final isInactive = WeeklyDateUtils.isUserInactive(
        lastActivity: lastActivity,
        referenceDate: refDate,
      );
      expect(isInactive, false);
    });

    test('Scenario 4: User inactive for more than 3 calendar months is inactive (true)', () {
      final lastActivity = DateTime(2025, 6, 1, 10, 0); // ~4.5 months ago
      final isInactive = WeeklyDateUtils.isUserInactive(
        lastActivity: lastActivity,
        referenceDate: refDate,
      );
      expect(isInactive, true);
    });

    test('Scenario 11: Month-end and leap-year calculations', () {
      // May 31 in a non-leap year (2026) -> Feb 28, 2026
      final dateNonLeap = DateTime(2026, 5, 31, 15, 0);
      final thresholdNonLeap = WeeklyDateUtils.getThreeMonthsAgo(dateNonLeap);
      expect(thresholdNonLeap, DateTime(2026, 2, 28, 15, 0));

      // May 31 in a leap year (2028) -> Feb 29, 2028
      final dateLeap = DateTime(2028, 5, 31, 15, 0);
      final thresholdLeap = WeeklyDateUtils.getThreeMonthsAgo(dateLeap);
      expect(thresholdLeap, DateTime(2028, 2, 29, 15, 0));

      // Jan 15, 2026 -> Oct 15, 2025 (year rollover)
      final dateJan = DateTime(2026, 1, 15, 10, 0);
      final thresholdJan = WeeklyDateUtils.getThreeMonthsAgo(dateJan);
      expect(thresholdJan, DateTime(2025, 10, 15, 10, 0));
    });

    test('Inactivity reminder content is formatted correctly', () {
      final content = NotificationService.getInactivityReminderContent();
      expect(content.title, 'ExpendiNote Reminder');
      expect(content.body, contains('It\'s been a while'));
    });
  });
}
