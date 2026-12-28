import 'package:flutter/foundation.dart';

import '../../../core/errors/failure.dart';
import '../../events/domain/event.dart';

@immutable
class GoogleCalendar {
  const GoogleCalendar({
    required this.id,
    required this.name,
    this.isPrimary = false,
  });

  /// For the primary calendar this is the account's email address.
  final String id;
  final String name;
  final bool isPrimary;
}

/// One event as Google holds it. A cancelled one may carry only its id.
@immutable
class RemoteEvent {
  const RemoteEvent({
    required this.id,
    this.cancelled = false,
    this.title = '',
    this.description = '',
    this.when,
    this.length,
    this.updated,
    this.seriesId,
    this.usyncId,
    this.rrule,
  });

  final String id;
  final bool cancelled;
  final String title;
  final String description;

  /// A timed event's zone is empty when Google does not say.
  final EventWhen? when;

  /// How long it lasts; USync has no end time, so this is only preserved.
  final Duration? length;
  final DateTime? updated;

  /// Set on one occurrence of a repeating event.
  final String? seriesId;

  /// The USync event this was copied from.
  final String? usyncId;

  /// How it repeats, without the `RRULE:` prefix.
  final String? rrule;

  bool get yearly => rrule?.contains('FREQ=YEARLY') ?? false;
}

/// A connection to one Google account.
abstract interface class CalendarApi {
  /// Calendars the user can write to.
  Future<List<GoogleCalendar>> calendars();

  /// Occurrences between [from] and [to], including cancelled ones.
  Future<List<RemoteEvent>> events(
      String calendarId, DateTime from, DateTime to);

  /// Null if this calendar never had it.
  Future<RemoteEvent?> get(String calendarId, String eventId);

  Future<void> insert(
    String calendarId, {
    required String id,
    required String usyncId,
    required String title,
    required String description,
    required EventWhen when,
    String? rrule,
  });

  /// Changes only the values given; an empty [rrule] stops the repeating.
  Future<void> update(
    String calendarId,
    RemoteEvent current, {
    String? title,
    String? description,
    EventWhen? when,
    String? rrule,
  });

  Future<void> delete(String calendarId, String eventId);
}

abstract interface class CalendarAuth {
  /// With [interactive] false nothing is shown; throws [CalendarAuthFailure]
  /// if the user has to be asked.
  Future<CalendarApi> open({String? accountEmail, required bool interactive});

  /// Takes back the access given to the app.
  Future<void> disconnect(String accountEmail);
}

class CalendarFailure extends Failure {
  const CalendarFailure(
      [super.message = 'Google Calendar could not be updated.']);
}

class CalendarAuthFailure extends CalendarFailure {
  const CalendarAuthFailure(
      [super.message = 'Calendar access is needed. Reconnect to continue.']);
}

class CalendarOfflineFailure extends CalendarFailure {
  const CalendarOfflineFailure(
      [super.message = 'Could not reach Google. Check your connection.']);
}

class CalendarGoneFailure extends CalendarFailure {
  const CalendarGoneFailure(
      [super.message = 'That calendar is no longer available. Choose again.']);
}
