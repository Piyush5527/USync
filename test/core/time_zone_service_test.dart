import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';

import '../helpers/fakes.dart';

void main() {
  test('accepts old zone names that devices still report', () {
    final zones = testZones('Asia/Calcutta');

    expect(zones.deviceZoneId, 'Asia/Calcutta');
    expect(
      zones.toUtc(
          const WallTime(CalendarDate(2026, 12, 23), 14, 55), 'Asia/Calcutta'),
      DateTime.utc(2026, 12, 23, 9, 25),
    );
  });
}
