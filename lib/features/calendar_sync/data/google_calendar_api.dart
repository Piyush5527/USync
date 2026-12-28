import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/time/calendar_date.dart';
import '../../events/domain/event.dart';
import '../domain/calendar_api.dart';

/// Gets an access token; [fresh] drops a cached one Google has refused.
typedef TokenProvider = Future<String> Function({bool fresh});

/// Google Calendar API v3 over HTTPS.
class GoogleCalendarApi implements CalendarApi {
  GoogleCalendarApi(
    this._client,
    this._token, {
    Future<void> Function(Duration)? delay,
  }) : _delay = delay ?? Future<void>.delayed;

  static const _host = 'www.googleapis.com';
  static const _base = '/calendar/v3';
  static const _usyncKey = 'usyncId';
  static const _retries = 2;

  final http.Client _client;
  final TokenProvider _token;
  final Future<void> Function(Duration) _delay;

  @override
  Future<List<GoogleCalendar>> calendars() async => [
        for (final item in await _pages(
            ['users', 'me', 'calendarList'], {'minAccessRole': 'writer'}))
          GoogleCalendar(
            id: item['id'] as String,
            name: (item['summaryOverride'] ?? item['summary'] ?? item['id'])
                as String,
            isPrimary: item['primary'] == true,
          ),
      ];

  @override
  Future<List<RemoteEvent>> events(
      String calendarId, DateTime from, DateTime to) async {
    final items = await _pages([
      'calendars',
      calendarId,
      'events'
    ], {
      'singleEvents': 'true',
      'showDeleted': 'true',
      'maxResults': '2500',
      'timeMin': from.toUtc().toIso8601String(),
      'timeMax': to.toUtc().toIso8601String(),
    });
    return [
      for (final item in items)
        // "Working from home" entries are not events.
        if (item['eventType'] != 'workingLocation') _parse(item),
    ];
  }

  @override
  Future<RemoteEvent?> get(String calendarId, String eventId) async {
    final body = await _send(
        'GET', ['calendars', calendarId, 'events', eventId],
        missingIsNull: true);
    return body == null ? null : _parse(body);
  }

  @override
  Future<void> insert(
    String calendarId, {
    required String id,
    required String usyncId,
    required String title,
    required String description,
    required EventWhen when,
    String? rrule,
  }) =>
      _send('POST', [
        'calendars',
        calendarId,
        'events'
      ], body: {
        'id': id,
        'summary': title,
        'description': description,
        ..._times(when, null),
        if (rrule != null) 'recurrence': ['RRULE:$rrule'],
        'extendedProperties': {
          'private': {_usyncKey: usyncId},
        },
      });

  @override
  Future<void> update(
    String calendarId,
    RemoteEvent current, {
    String? title,
    String? description,
    EventWhen? when,
    String? rrule,
  }) =>
      _send('PATCH', [
        'calendars',
        calendarId,
        'events',
        current.id
      ], body: {
        if (title != null) 'summary': title,
        if (description != null) 'description': description,
        if (when != null) ..._times(when, current),
        if (rrule != null)
          'recurrence': rrule.isEmpty ? <String>[] : ['RRULE:$rrule'],
      });

  @override
  Future<void> delete(String calendarId, String eventId) =>
      _send('DELETE', ['calendars', calendarId, 'events', eventId],
          missingIsNull: true);

  /// Start and end. The old length is kept; a new event gets an hour or a day.
  Map<String, Object?> _times(EventWhen when, RemoteEvent? current) {
    final sameKind = current?.when.runtimeType == when.runtimeType;
    final length = sameKind ? current!.length : null;
    switch (when) {
      // To-dos are never sent.
      case UndatedWhen():
        return const {};
      case AllDayWhen(:final date):
        final days = length?.inDays ?? 1;
        final end = CalendarDate.fromDateTime(
            DateTime.utc(date.year, date.month, date.day + days));
        // Nulls clear a previous timed value when patching.
        return {
          'start': {'date': date.toIso(), 'dateTime': null, 'timeZone': null},
          'end': {'date': end.toIso(), 'dateTime': null, 'timeZone': null},
        };
      case TimedWhen(:final startUtc, :final timeZone):
        final end = startUtc.add(length ?? const Duration(hours: 1));
        Map<String, Object?> at(DateTime value) => {
              'date': null,
              'dateTime': value.toUtc().toIso8601String(),
              'timeZone': timeZone,
            };
        return {'start': at(startUtc), 'end': at(end)};
    }
  }

  RemoteEvent _parse(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final seriesId = json['recurringEventId'] as String?;
    final extended = json['extendedProperties'] as Map<String, dynamic>?;
    final usyncId =
        (extended?['private'] as Map<String, dynamic>?)?[_usyncKey] as String?;
    if (json['status'] == 'cancelled') {
      return RemoteEvent(
          id: id, cancelled: true, seriesId: seriesId, usyncId: usyncId);
    }

    final start = json['start'] as Map<String, dynamic>?;
    final end = json['end'] as Map<String, dynamic>?;
    EventWhen? when;
    Duration? length;
    if (start?['date'] != null) {
      final first = CalendarDate.parse(start!['date'] as String);
      when = AllDayWhen(first);
      if (end?['date'] != null) {
        length = Duration(
            days: first.daysUntil(CalendarDate.parse(end!['date'] as String)));
      }
    } else if (start?['dateTime'] != null) {
      final first = DateTime.parse(start!['dateTime'] as String).toUtc();
      when = TimedWhen(
          startUtc: first, timeZone: (start['timeZone'] ?? '') as String);
      if (end?['dateTime'] != null) {
        length = DateTime.parse(end!['dateTime'] as String).difference(first);
      }
    }
    final updated = json['updated'] as String?;
    return RemoteEvent(
      id: id,
      title: (json['summary'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      when: when,
      length: length,
      updated: updated == null ? null : DateTime.parse(updated).toUtc(),
      seriesId: seriesId,
      usyncId: usyncId,
      rrule: (json['recurrence'] as List?)
          ?.cast<String>()
          .where((r) => r.startsWith('RRULE:'))
          .firstOrNull
          ?.substring('RRULE:'.length),
    );
  }

  Future<List<Map<String, dynamic>>> _pages(
      List<String> path, Map<String, String> query) async {
    final items = <Map<String, dynamic>>[];
    String? page;
    do {
      final body = await _send('GET', path,
          query: {...query, if (page != null) 'pageToken': page});
      items.addAll(
          (body!['items'] as List? ?? const []).cast<Map<String, dynamic>>());
      page = body['nextPageToken'] as String?;
    } while (page != null);
    return items;
  }

  /// Retries a busy server, and a refused token once.
  Future<Map<String, dynamic>?> _send(
    String method,
    List<String> path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    bool missingIsNull = false,
  }) async {
    final uri = Uri(
      scheme: 'https',
      host: _host,
      pathSegments: [..._base.substring(1).split('/'), ...path],
      queryParameters: query,
    );
    var fresh = false;
    var attempt = 0;
    while (true) {
      final request = http.Request(method, uri)
        ..headers[HttpHeaders.authorizationHeader] =
            'Bearer ${await _token(fresh: fresh)}';
      if (body != null) {
        request
          ..headers[HttpHeaders.contentTypeHeader] = 'application/json'
          ..body = jsonEncode(body);
      }
      final http.Response response;
      try {
        response = await http.Response.fromStream(
            await _client.send(request).timeout(const Duration(seconds: 20)));
      } on TimeoutException {
        throw const CalendarOfflineFailure();
      } on IOException {
        throw const CalendarOfflineFailure();
      } on http.ClientException {
        throw const CalendarOfflineFailure();
      }

      final status = response.statusCode;
      if (status >= 200 && status < 300) {
        return response.body.isEmpty
            ? const {}
            : jsonDecode(utf8.decode(response.bodyBytes))
                as Map<String, dynamic>;
      }
      if (missingIsNull && (status == 404 || status == 410)) return null;
      final reason = _reason(response);
      final busy = status == 429 ||
          status >= 500 ||
          (status == 403 && reason.toLowerCase().contains('ratelimit'));
      if (busy && attempt < _retries) {
        await _delay(Duration(seconds: 1 << attempt++));
        continue;
      }
      if (status == 401) {
        if (fresh) throw const CalendarAuthFailure();
        fresh = true;
        continue;
      }
      if (reason == 'insufficientPermissions') {
        throw const CalendarAuthFailure();
      }
      if (reason == 'accessNotConfigured') {
        throw const CalendarAuthFailure(
            'The Google Calendar API is not enabled for this app. Enable it '
            'in Google Cloud, then try again.');
      }
      if (busy) {
        throw const CalendarOfflineFailure(
            'Google is busy. Try again in a while.');
      }
      throw CalendarFailure('Google Calendar refused a change ($status).');
    }
  }

  /// Google's short error code; the message itself is never kept.
  String _reason(http.Response response) {
    try {
      final error = (jsonDecode(response.body) as Map)['error'] as Map;
      return ((error['errors'] as List).first as Map)['reason'] as String;
    } on Object {
      return '';
    }
  }
}
