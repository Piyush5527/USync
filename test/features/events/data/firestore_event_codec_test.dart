import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/data/firestore_event_codec.dart';
import 'package:usync/features/events/domain/event.dart';

import '../../../helpers/fakes.dart';

void main() {
  test('stores date-times as Timestamps and null fields as null', () {
    final event = makeEvent(
      priority: EventPriority.high,
      when: TimedWhen(startUtc: testNow, timeZone: 'Asia/Kolkata'),
    );
    final data = FirestoreEventCodec.encode(event);

    expect(data['startAtUtc'], isA<Timestamp>());
    expect(data['createdAt'], isA<Timestamp>());
    expect(data['deletedAt'], isNull);
    expect(data['priority'], 'high');
    expect(data['scope'], 'personal');
    expect(data['createdBy'], 'u1');
  });

  test('timed event round trips', () {
    final event = makeEvent(
      priority: EventPriority.veryHigh,
      when: TimedWhen(startUtc: testNow, timeZone: 'Asia/Kolkata'),
    );
    final copy = FirestoreEventCodec.decode(FirestoreEventCodec.encode(event));

    expect(copy.when, event.when);
    expect(copy.priority, EventPriority.veryHigh);
    expect(copy.createdAt, event.createdAt);
  });

  test('all-day occasion round trips with no Timestamp start', () {
    final event = makeEvent(
      category: EventCategory.occasion,
      when: const AllDayWhen(CalendarDate(1990, 12, 25)),
    );
    final data = FirestoreEventCodec.encode(event);

    expect(data['startAtUtc'], isNull);
    expect(data['date'], '1990-12-25');
    expect(data['recurrenceRule'], 'FREQ=YEARLY');
    expect(FirestoreEventCodec.decode(data).when, event.when);
  });

  test('tombstone survives a round trip', () {
    final deleted = makeEvent().markDeleted(testNow);
    final copy =
        FirestoreEventCodec.decode(FirestoreEventCodec.encode(deleted));
    expect(copy.isDeleted, isTrue);
  });

  test('malformed documents throw so the repository can skip them', () {
    expect(() => FirestoreEventCodec.decode({'id': 'x'}), throwsA(anything));
  });
}
