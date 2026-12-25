import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/calendar_sync/data/google_calendar_api.dart';
import 'package:usync/features/calendar_sync/domain/calendar_api.dart';
import 'package:usync/features/events/domain/event.dart';

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

void main() {
  final from = DateTime.utc(2026);
  final to = DateTime.utc(2027);

  GoogleCalendarApi api(
    Future<http.Response> Function(http.Request) handler, {
    TokenProvider? token,
  }) =>
      GoogleCalendarApi(
        MockClient(handler),
        token ?? ({bool fresh = false}) async => 'token',
        delay: (_) async {},
      );

  test('reads every page, all-day, timed and cancelled events', () async {
    final events = await api((request) async {
      expect(request.url.queryParameters['singleEvents'], 'true');
      expect(request.url.queryParameters['showDeleted'], 'true');
      if (request.url.queryParameters['pageToken'] == null) {
        return json({
          'nextPageToken': '2',
          'items': [
            {
              'id': 'a',
              'summary': 'Trip',
              'start': {'date': '2026-03-01'},
              'end': {'date': '2026-03-04'},
            },
          ],
        });
      }
      return json({
        'items': [
          {
            'id': 'b',
            'start': {
              'dateTime': '2026-03-02T10:00:00+05:30',
              'timeZone': 'Asia/Kolkata',
            },
            'end': {'dateTime': '2026-03-02T10:30:00+05:30'},
          },
          {'id': 'c', 'status': 'cancelled'},
          {'id': 'd', 'eventType': 'workingLocation'},
        ],
      });
    }).events('me@example.com', from, to);

    expect(events.map((e) => e.id), ['a', 'b', 'c']);
    expect(events[0].when, const AllDayWhen(CalendarDate(2026, 3, 1)));
    expect(events[0].length, const Duration(days: 3));
    expect((events[1].when! as TimedWhen).startUtc,
        DateTime.utc(2026, 3, 2, 4, 30));
    expect(events[1].length, const Duration(minutes: 30));
    expect(events[2].cancelled, isTrue);
  });

  test('moving an event keeps its length', () async {
    late Map<String, dynamic> sent;
    await api((request) async {
      expect(request.method, 'PATCH');
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return json({});
    }).update(
      'cal',
      RemoteEvent(
        id: 'a',
        when: TimedWhen(startUtc: DateTime.utc(2026), timeZone: 'UTC'),
        length: const Duration(minutes: 30),
      ),
      when: TimedWhen(startUtc: DateTime.utc(2026, 5, 1, 9), timeZone: 'UTC'),
    );

    expect(sent.keys, ['start', 'end']);
    expect(sent['end']['dateTime'], '2026-05-01T09:30:00.000Z');
  });

  test('a missing event is null', () async {
    final found = await api((_) async => json({}, 404)).get('cal', 'x');
    expect(found, isNull);
  });

  test('a refused token is replaced once, then access is needed', () async {
    final asked = <bool>[];
    final client = api(
      (_) async => json({}, 401),
      token: ({bool fresh = false}) async {
        asked.add(fresh);
        return 'token';
      },
    );

    await expectLater(client.calendars(), throwsA(isA<CalendarAuthFailure>()));
    expect(asked, [false, true]);
  });

  test('a busy server is retried', () async {
    var calls = 0;
    final calendars = await api((_) async => ++calls < 3
        ? json({}, 503)
        : json({
            'items': [
              {'id': 'me@example.com', 'summary': 'Me', 'primary': true},
            ],
          })).calendars();

    expect(calls, 3);
    expect(calendars.single.isPrimary, isTrue);
  });

  test('no connection is reported as offline', () async {
    final client = api((_) async => throw http.ClientException('down'));
    await expectLater(
        client.calendars(), throwsA(isA<CalendarOfflineFailure>()));
  });
}
