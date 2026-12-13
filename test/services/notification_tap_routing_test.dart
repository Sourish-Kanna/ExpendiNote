import 'package:expend_note/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationService tap routing', () {
    test('buffers cold-start payload until registerTapHandler is called', () {
      final received = <String?>[];
      final service = NotificationService.instance;

      // Simulate a cold-start payload arriving before UI/app init registers a handler.
      service.handleNotificationPayload(
        NotificationService.weeklyReportPayload,
      );
      expect(received, isEmpty);

      service.registerTapHandler(received.add);
      expect(received, [NotificationService.weeklyReportPayload]);
    });

    test(
      'dispatches payload immediately when handler is already registered',
      () {
        final received = <String?>[];
        final service = NotificationService.instance;

        service.registerTapHandler(received.add);
        service.handleNotificationPayload(
          NotificationService.weeklyReportPayload,
        );

        expect(received, [NotificationService.weeklyReportPayload]);
      },
    );
  });
}
