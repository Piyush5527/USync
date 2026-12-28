import 'dart:convert';

import '../../../core/errors/failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/time/clock.dart';
import '../../../core/time/time_zone_service.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_repository.dart';
import '../../events/domain/event_validator.dart';
import 'calendar_api.dart';
import 'calendar_sync_store.dart';

const syncMonthsBack = 1;
const syncMonthsAhead = 12;

/// Google accepts its own id on insert, so a repeat cannot make a copy.
String googleIdFor(String eventId) =>
    RegExp(r'^[0-9a-v]{5,1024}$').hasMatch(eventId)
        ? eventId
        : 'usync${[
            for (final b in utf8.encode(eventId))
              b.toRadixString(16).padLeft(2, '0')
          ].join()}';

/// The values kept the same on both sides.
typedef _Content = ({String title, String description, EventWhen when});

/// Makes a USync user's events and one Google calendar match.
class CalendarSyncEngine {
  CalendarSyncEngine({
    required EventRepository events,
    required CalendarSyncStore store,
    required Clock clock,
    required TimeZoneService zones,
    required AppLogger logger,
  })  : _events = events,
        _store = store,
        _clock = clock,
        _zones = zones,
        _logger = logger;

  final EventRepository _events;
  final CalendarSyncStore _store;
  final Clock _clock;
  final TimeZoneService _zones;
  final AppLogger _logger;

  /// Returns how many events could not be synced.
  Future<int> sync(String uid, CalendarApi api, String calendarId) async {
    // A missing calendar must not look like every event was deleted.
    final calendars = await api.calendars();
    if (!calendars.any((c) => c.id == calendarId)) {
      throw const CalendarGoneFailure();
    }

    final now = _clock.now().toUtc();
    final from = DateTime.utc(now.year, now.month - syncMonthsBack, now.day);
    final to = DateTime.utc(now.year, now.month + syncMonthsAhead, now.day);

    // To-dos without a date have no place on a calendar.
    final local = {
      for (final e in await _loadEvents(uid))
        if (!e.isUndated) e.id: e
    };
    final links = _store.links(uid);
    final listed = await api.events(calendarId, from, to);

    final ownIds = {
      for (final e in local.values)
        if (!e.isFromGoogle) googleIdFor(e.id): e.id,
      for (final entry in links.entries) entry.value.googleId: entry.key,
    };
    final remote = <String, RemoteEvent>{};
    final series = <String, String>{};
    for (final event in listed) {
      final usyncId = event.usyncId ?? ownIds[event.seriesId];
      if (event.seriesId != null && usyncId != null) {
        // An occurrence of a copied occasion: the series is what counts.
        series[usyncId] = event.seriesId!;
        continue;
      }
      final id = usyncId ?? ownIds[event.id] ?? '$googleEventPrefix${event.id}';
      remote[id] = event;
    }

    var failed = 0;
    try {
      for (final id in {...local.keys, ...remote.keys, ...series.keys}) {
        try {
          await _reconcile(
            uid: uid,
            api: api,
            calendarId: calendarId,
            id: id,
            local: local[id],
            listed: remote[id],
            seriesId: series[id],
            links: links,
            from: from,
            to: to,
          );
        } on CalendarAuthFailure {
          rethrow;
        } on CalendarOfflineFailure {
          rethrow;
        } on Object catch (e) {
          failed++;
          _logger.info('calendar.event_not_synced:${e.runtimeType}');
        }
      }
    } finally {
      await _store.saveLinks(uid, links);
    }
    return failed;
  }

  Future<List<Event>> _loadEvents(String uid) async {
    try {
      return await _events.allEvents(uid);
    } on StorageFailure {
      throw const CalendarOfflineFailure(
          'Could not load your events. Check your connection.');
    }
  }

  Future<void> _reconcile({
    required String uid,
    required CalendarApi api,
    required String calendarId,
    required String id,
    required Event? local,
    required RemoteEvent? listed,
    required String? seriesId,
    required Map<String, SyncLink> links,
    required DateTime from,
    required DateTime to,
  }) async {
    final link = links[id];
    var remote = listed;

    if (remote == null) {
      // Not in the listing: ask before deciding anything.
      final deleted = local?.isDeleted ?? false;
      final wanted = link != null ||
          seriesId != null ||
          (local != null && !deleted && _inWindow(local, from, to));
      if (!wanted) return;
      // A live event outside the window is left alone on both sides.
      if (local != null && !deleted && !_inWindow(local, from, to)) return;

      final googleId = link?.googleId ??
          seriesId ??
          (id.startsWith(googleEventPrefix)
              ? id.substring(googleEventPrefix.length)
              : googleIdFor(id));
      remote = await api.get(calendarId, googleId);

      if (remote == null) {
        if (local == null || deleted) {
          links.remove(id);
        } else if (link != null) {
          await _events.delete(uid, id, _clock.now().toUtc());
          links.remove(id);
        } else if (!local.isFromGoogle) {
          await api.insert(
            calendarId,
            id: googleId,
            usyncId: id,
            title: local.title,
            description: local.description,
            when: local.when,
            rrule: _rruleFor(local),
          );
          links[id] = SyncLink(googleId, _hash(_contentOf(local)));
        }
        return;
      }
    }

    if (remote.cancelled) {
      if (local != null && !local.isDeleted) {
        await _events.delete(uid, id, _clock.now().toUtc());
      }
      links.remove(id);
      return;
    }
    if (local != null && local.isDeleted) {
      await api.delete(calendarId, remote.id);
      links.remove(id);
      return;
    }

    final theirs = _contentFrom(remote);
    if (theirs == null) return;
    if (local == null) {
      await _events.save(uid, _newEvent(uid, id, remote, theirs));
      links[id] = SyncLink(remote.id, _hash(theirs));
      return;
    }

    final ours = _contentOf(local);
    final rrule = _newRrule(local, remote);
    if (ours == theirs) {
      if (rrule != null) await api.update(calendarId, remote, rrule: rrule);
      links[id] = SyncLink(remote.id, _hash(ours));
      return;
    }
    final ourChange = _hash(ours) != link?.contentHash;
    final theirChange = _hash(theirs) != link?.contentHash;
    // Both changed, or never synced on this phone: the newer one wins.
    final takeTheirs = ourChange && theirChange
        ? (remote.updated?.isAfter(local.updatedAt) ?? false)
        : theirChange;

    if (takeTheirs) {
      if (rrule != null) await api.update(calendarId, remote, rrule: rrule);
      await _events.save(uid, _merged(local, theirs));
      links[id] = SyncLink(remote.id, _hash(theirs));
    } else {
      await api.update(
        calendarId,
        remote,
        title: ours.title == theirs.title ? null : ours.title,
        description:
            ours.description == theirs.description ? null : ours.description,
        when: ours.when == theirs.when ? null : ours.when,
        rrule: rrule,
      );
      links[id] = SyncLink(remote.id, _hash(ours));
    }
  }

  /// Google's form of how an event repeats; null when it does not.
  String? _rruleFor(Event event) {
    final recurrence = event.recurrence;
    if (recurrence == null) return null;
    var rule = recurrence.rrule;

    final day = switch (event.when) {
      AllDayWhen(:final date) => date.day,
      TimedWhen(:final startUtc, :final timeZone) =>
        _zones.toWallTime(startUtc, timeZone).date.day,
      UndatedWhen() => 1,
    };
    // Short months use their last day, as the app does.
    if (recurrence.frequency == RecurrenceFrequency.monthly && day > 28) {
      final days = [for (var d = 28; d <= day; d++) d].join(',');
      rule = '$rule;BYMONTHDAY=$days;BYSETPOS=-1';
    }

    final ended = event.completedAt?.toUtc();
    if (event.isSeries && ended != null) {
      String two(int v) => v.toString().padLeft(2, '0');
      final date = '${ended.year}${two(ended.month)}${two(ended.day)}';
      final time =
          'T${two(ended.hour)}${two(ended.minute)}${two(ended.second)}Z';
      rule = '$rule;UNTIL=$date${event.when is AllDayWhen ? '' : time}';
    }
    return rule;
  }

  /// The repeat to send to Google: null to leave it, empty to stop it. A
  /// later change made in Google is left alone.
  String? _newRrule(Event local, RemoteEvent remote) {
    if (local.isFromGoogle) return null;
    if (remote.updated?.isAfter(local.updatedAt) ?? false) return null;
    (String?, bool) shape(String? rule) => (
          RegExp('FREQ=[A-Z]+').firstMatch(rule ?? '')?.group(0),
          rule?.contains('UNTIL=') ?? false,
        );
    final ours = _rruleFor(local);
    return shape(ours) == shape(remote.rrule) ? null : ours ?? '';
  }

  bool _inWindow(Event event, DateTime from, DateTime to) {
    if (event.isRecurring) return true;
    final start = switch (event.when) {
      TimedWhen(:final startUtc) => startUtc,
      AllDayWhen(:final date) => DateTime.utc(date.year, date.month, date.day),
      UndatedWhen() => null,
    };
    if (start == null) return false;
    return !start.isBefore(from) && start.isBefore(to);
  }

  _Content _contentOf(Event e) =>
      (title: e.title, description: e.description, when: e.when);

  /// Google's values, cut to what USync can hold.
  _Content? _contentFrom(RemoteEvent remote) {
    var when = remote.when;
    if (when == null) return null;
    if (when is TimedWhen && !_zones.isValidZone(when.timeZone)) {
      when = TimedWhen(startUtc: when.startUtc, timeZone: _zones.deviceZoneId);
    }
    final title = _cut(remote.title.trim(), EventValidator.maxTitleLength);
    return (
      title: title.isEmpty ? '(No title)' : title,
      description:
          _cut(remote.description.trim(), EventValidator.maxDescriptionLength),
      when: when,
    );
  }

  static String _cut(String text, int max) {
    if (text.length <= max) return text;
    // Never split a two-part character such as an emoji.
    final last = text.codeUnitAt(max - 1);
    final end = last >= 0xD800 && last <= 0xDBFF ? max - 1 : max;
    return text.substring(0, end).trim();
  }

  Event _newEvent(String uid, String id, RemoteEvent remote, _Content content) {
    final now = _clock.now().toUtc();
    return Event(
      id: id,
      title: content.title,
      description: content.description,
      category: remote.yearly ? EventCategory.occasion : EventCategory.event,
      priority: remote.yearly ? null : EventPriority.normal,
      when: content.when,
      recurrence: remote.yearly ? RecurrenceRule.yearly : null,
      scope: EventScope.personal,
      createdBy: uid,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Priority and category are USync's own and are kept.
  Event _merged(Event local, _Content content) => Event(
        id: local.id,
        title: content.title,
        description: content.description,
        category: local.category,
        priority: local.priority,
        when: content.when,
        recurrence: local.recurrence,
        scope: local.scope,
        createdBy: local.createdBy,
        createdAt: local.createdAt,
        updatedAt: _clock.now().toUtc(),
        // A task moved in Google has to be done again.
        completedAt: local.when == content.when ? local.completedAt : null,
      );

  /// A short stable fingerprint, so event text is not stored twice (FNV-1a).
  static String _hash(_Content content) {
    final when = switch (content.when) {
      AllDayWhen(:final date) => date.toIso(),
      TimedWhen(:final startUtc, :final timeZone) =>
        '${startUtc.millisecondsSinceEpoch} $timeZone',
      UndatedWhen() => '',
    };
    var hash = 0xcbf29ce484222325;
    for (final byte in utf8
        .encode('${content.title}\u0000${content.description}\u0000$when')) {
      hash = (hash ^ byte) * 0x100000001b3;
    }
    return hash.toRadixString(16);
  }
}
