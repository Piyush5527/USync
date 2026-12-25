import 'package:flutter/foundation.dart';

/// Which calendar this phone syncs with.
@immutable
class CalendarConnection {
  const CalendarConnection({
    required this.calendarId,
    required this.calendarName,
    required this.accountEmail,
    this.lastSyncedAt,
  });

  final String calendarId;
  final String calendarName;
  final String accountEmail;
  final DateTime? lastSyncedAt;

  CalendarConnection syncedAt(DateTime at) => CalendarConnection(
        calendarId: calendarId,
        calendarName: calendarName,
        accountEmail: accountEmail,
        lastSyncedAt: at,
      );
}

/// A USync event's Google copy, and what both held after the last sync.
@immutable
class SyncLink {
  const SyncLink(this.googleId, this.contentHash);

  final String googleId;
  final String contentHash;
}

abstract interface class CalendarSyncStore {
  CalendarConnection? connection(String uid);

  /// Keyed by USync event id.
  Map<String, SyncLink> links(String uid);

  Future<void> saveConnection(String uid, CalendarConnection connection);

  Future<void> saveLinks(String uid, Map<String, SyncLink> links);

  Future<void> clear(String uid);
}

class InMemoryCalendarSyncStore implements CalendarSyncStore {
  final _connections = <String, CalendarConnection>{};
  final _links = <String, Map<String, SyncLink>>{};

  @override
  CalendarConnection? connection(String uid) => _connections[uid];

  @override
  Map<String, SyncLink> links(String uid) => {...?_links[uid]};

  @override
  Future<void> saveConnection(
          String uid, CalendarConnection connection) async =>
      _connections[uid] = connection;

  @override
  Future<void> saveLinks(String uid, Map<String, SyncLink> links) async =>
      _links[uid] = {...links};

  @override
  Future<void> clear(String uid) async {
    _connections.remove(uid);
    _links.remove(uid);
  }
}
